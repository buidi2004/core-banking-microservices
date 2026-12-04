# frozen_string_literal: true

require 'rack/test'
require 'json'
require_relative '../app'

RSpec.describe 'AML Compliance Service (Ruby + MongoDB Design)' do
  include Rack::Test::Methods

  let(:memory_cases) { {} }
  let(:memory_events) { Hash.new { |h, k| h[k] = [] } }
  let(:sanctions) do
    [
      {
        'entryCode' => 'OFAC-SDN-001',
        'listSource' => 'OFAC_SDN',
        'riskLevel' => 'HIGH',
        'primaryName' => 'VIKTOR PETROV',
        'normalizedAliases' => ['viktor petrov'],
        'documentNumbers' => ['P99887766'],
        'swiftCodes' => ['VTBRRUMM'],
        'country' => 'RU',
        'active' => true
      }
    ]
  end

  let(:fake_repo) do
    cases = memory_cases
    events = memory_events
    sancs = sanctions
    repo = Object.new
    repo.define_singleton_method(:active_sanctions) { sancs }
    repo.define_singleton_method(:record_screening_log) { |_doc| true }
    repo.define_singleton_method(:record_edge_and_detect_cycle) { |from_user_id:, to_user_id:, **_rest| to_user_id == 'cycle-target' && !from_user_id.empty? }
    repo.define_singleton_method(:list_cases) { |status: nil| cases.values.select { |c| status.nil? || c['status'] == status.upcase } }
    repo.define_singleton_method(:create_case) do |transaction_id:, customer_id:, reason:, sla_hours:, actor_id:, **_rest|
      id = 'case-1'
      doc = { 'id' => id, 'transactionId' => transaction_id, 'customerId' => customer_id, 'status' => 'OPEN', 'reason' => reason, 'createdBy' => actor_id, 'slaHours' => sla_hours }
      cases[id] = doc
      events[id] << { 'id' => 'evt-1', 'caseId' => id, 'actorId' => actor_id, 'action' => 'OPENED', 'reason' => reason }
      doc
    end
    repo.define_singleton_method(:transition_case) do |case_id:, next_status:, reason:, actor_id:|
      c = cases[case_id] or raise ArgumentError, 'AML case not found'
      raise StandardError, 'Invalid AML transition' unless AmlEngine.valid_transition?(c['status'], next_status)

      c['status'] = next_status
      events[case_id] << { 'id' => 'evt-2', 'caseId' => case_id, 'actorId' => actor_id, 'action' => next_status, 'reason' => reason }
      c
    end
    repo.define_singleton_method(:list_events) { |case_id| events[case_id] }
    repo
  end

  let(:app) do
    facade = AmlServiceFacade.new(repo: fake_repo, redis: nil, payment_service_url: 'http://127.0.0.1:65534', internal_api_key: 'test-key')
    AmlComplianceApp.set :aml_repo, fake_repo
    AmlComplianceApp.set :aml_facade, facade
    AmlComplianceApp.set :internal_api_key, 'test-key'
    AmlComplianceApp
  end

  it 'screens Vietnamese accents and sanction hits accurately' do
    expect(AmlEngine.normalize_text('Nguyễn Văn Đồ')).to eq('nguyen van do')
    post '/internal/v1/aml/screen',
         JSON.generate({ beneficiaryName: 'Viktor Petrov', swiftCode: 'VTBRRUMM', countryCode: 'RU', amountVnd: 25_000_000 }),
         { 'CONTENT_TYPE' => 'application/json', 'HTTP_X_INTERNAL_KEY' => 'test-key' }

    expect(last_response.status).to eq(200)
    body = JSON.parse(last_response.body)
    expect(body.dig('data', 'decision')).to eq('BLOCK')
  end

  it 'auto-creates AML case for >= 400M PCRT transaction and allows manager transitions' do
    post '/internal/v1/aml/evaluate-transaction',
         JSON.generate({ transactionId: 'tx-big-1', sourceUserId: 'user-a', targetUserId: 'user-b', amount: 450_000_000, status: 'SUCCESS', type: 'TRANSFER' }),
         { 'CONTENT_TYPE' => 'application/json', 'HTTP_X_INTERNAL_KEY' => 'test-key' }

    expect(last_response.status).to eq(200)
    eval_body = JSON.parse(last_response.body)
    expect(eval_body.dig('data', 'triggered')).to be true
    case_id = eval_body.dig('data', 'case', 'id')

    post "/api/v1/aml/cases/#{case_id}/status",
         JSON.generate({ status: 'FROZEN', reason: 'Confirm PCRT 400M alert' }),
         { 'CONTENT_TYPE' => 'application/json', 'HTTP_X_USER_ID' => 'mgr-1', 'HTTP_X_USER_ROLE' => 'ROLE_MANAGER' }

    expect(last_response.status).to eq(200)
    expect(JSON.parse(last_response.body).dig('data', 'status')).to eq('FROZEN')
  end

  it 'rejects non-manager roles on AML case endpoints' do
    get '/api/v1/aml/cases', {}, { 'HTTP_X_USER_ID' => 'user-1', 'HTTP_X_USER_ROLE' => 'ROLE_USER' }
    expect(last_response.status).to eq(403)
  end
end
