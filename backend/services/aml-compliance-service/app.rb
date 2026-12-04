# frozen_string_literal: true

require 'sinatra/base'
require 'rack/utils'
require 'json'
require 'mongo'
require 'redis'
require 'rdkafka'
require_relative 'lib/aml_engine'
require_relative 'lib/mongo_repository'
require_relative 'lib/aml_service_facade'

class AmlComplianceApp < Sinatra::Base
  set :show_exceptions, false
  set :host_authorization, { permitted_hosts: [] }

  def self.build_default_facade
    mongo_uri = ENV.fetch('MONGODB_URI', 'mongodb://mongodb-aml:27017/ewallet_aml_db?replicaSet=rs0')
    redis_url = ENV.fetch('REDIS_URL', 'redis://redis:6379/0')
    payment_url = ENV.fetch('PAYMENT_SERVICE_URL', 'http://payment-service:8083')
    internal_key = ENV.fetch('INTERNAL_API_KEY', 'senhong-internal-chatbot-key-2026')

    Mongo::Logger.logger.level = ::Logger::WARN
    mongo_client = Mongo::Client.new(mongo_uri)
    repo = MongoAmlRepository.new(mongo_client)
    repo.ensure_indexes_and_seed!
    redis = Redis.new(url: redis_url)
    [repo, AmlServiceFacade.new(repo: repo, redis: redis, payment_service_url: payment_url, internal_api_key: internal_key)]
  end

  helpers do
    def json_body
      raw = request.body.read
      return {} if raw.nil? || raw.strip.empty?

      JSON.parse(raw)
    rescue JSON::ParserError
      halt 400, json_error('BAD_REQUEST', 'Du lieu JSON khong hop le')
    end

    def json_ok(message, data, code = 200)
      status code
      content_type :json
      JSON.generate({ success: true, message: message, data: data, errorCode: nil })
    end

    def json_error(code, message, http_status = 400)
      status http_status
      content_type :json
      JSON.generate({ success: false, message: message, data: nil, errorCode: code })
    end

    def require_manager!
      roles = "#{request.env['HTTP_X_USER_ROLE']},#{request.env['HTTP_X_USER_ROLES']}".upcase
      allowed = %w[MANAGER ADMIN COMPLIANCE AUDITOR].any? { |r| roles.include?(r) }
      halt 403, json_error('FORBIDDEN', 'Only Manager, Admin or Compliance Officer may access AML cases', 403) unless allowed
    end

    def require_user!
      actor = request.env['HTTP_X_USER_ID'].to_s.strip
      halt 401, json_error('UNAUTHORIZED', 'Missing trusted user', 401) if actor.empty?
      actor
    end

    def require_internal_key!
      expected = settings.internal_api_key
      provided = request.env['HTTP_X_INTERNAL_KEY'].to_s
      return if !expected.empty? && Rack::Utils.secure_compare(expected, provided)

      halt 401, json_error('UNAUTHORIZED', 'Invalid X-Internal-Key', 401)
    end
  end

  get '/healthz' do
    json_ok('UP', { status: 'UP', service: 'aml-compliance-service', language: 'ruby', database: 'mongodb-7' })
  end

  get '/api/v1/aml/cases' do
    require_manager!
    cases = settings.aml_repo.list_cases(status: params['status'])
    json_ok('AML cases retrieved', cases)
  end

  get '/api/v1/aml/cases/overdue' do
    require_manager!
    json_ok('Overdue AML cases retrieved', settings.aml_repo.overdue_cases)
  end

  post '/api/v1/aml/cases' do
    require_manager!
    actor = require_user!
    body = json_body
    begin
      created = settings.aml_repo.create_case(
        transaction_id: body['transactionId'],
        customer_id: body['customerId'],
        reason: body['reason'],
        sla_hours: body['slaHours'] || 24,
        actor_id: actor
      )
      json_ok('AML case created', created, 201)
    rescue ArgumentError => e
      json_error('BAD_REQUEST', e.message, 400)
    rescue StandardError => e
      json_error('ILLEGAL_STATE', e.message, 400)
    end
  end

  post '/api/v1/aml/cases/:id/assign' do
    require_manager!
    actor = require_user!
    body = json_body
    begin
      updated = settings.aml_repo.assign_case(
        case_id: params['id'],
        assignee_id: body['assigneeId'],
        reason: body['reason'],
        actor_id: actor
      )
      json_ok('AML case assigned', updated)
    rescue ArgumentError => e
      json_error('BAD_REQUEST', e.message, 400)
    rescue StandardError => e
      json_error('ILLEGAL_STATE', e.message, 400)
    end
  end

  post '/api/v1/aml/cases/:id/status' do
    require_manager!
    actor = require_user!
    body = json_body
    begin
      updated = settings.aml_facade.transition_with_side_effects(
        case_id: params['id'],
        next_status: body['status'],
        reason: body['reason'],
        actor_id: actor
      )
      json_ok('AML case status updated', updated)
    rescue ArgumentError => e
      json_error('BAD_REQUEST', e.message, 400)
    rescue StandardError => e
      json_error('ILLEGAL_STATE', e.message, 400)
    end
  end

  get '/api/v1/aml/cases/:id/events' do
    require_manager!
    begin
      events = settings.aml_repo.list_events(params['id'])
      json_ok('AML case audit events retrieved', events)
    rescue ArgumentError => e
      json_error('BAD_REQUEST', e.message, 400)
    end
  end

  post '/internal/v1/aml/screen' do
    require_internal_key!
    result = settings.aml_facade.screen_payload(json_body)
    json_ok('AML screening completed', result)
  end

  post '/internal/v1/aml/evaluate-transaction' do
    require_internal_key!
    result = settings.aml_facade.evaluate_transaction_event(json_body)
    json_ok('AML transaction evaluation completed', result)
  end
end
