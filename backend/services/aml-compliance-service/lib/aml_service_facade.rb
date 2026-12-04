# frozen_string_literal: true

require 'json'
require 'net/http'
require 'uri'
require_relative 'aml_engine'

class AmlServiceFacade
  def initialize(repo:, redis:, payment_service_url:, internal_api_key:)
    @repo = repo
    @redis = redis
    @payment_service_url = payment_service_url
    @internal_api_key = internal_api_key
  end

  def screen_payload(payload)
    beneficiary = payload['beneficiaryName'] || payload['customerName'] || ''
    swift_code = payload['swiftCode'] || ''
    country = payload['countryCode'] || 'VN'
    doc_num = payload['documentNumber'] || payload['beneficiaryAccount'] || ''
    result = AmlEngine.evaluate_sanction_match(
      beneficiary_name: beneficiary,
      swift_code: swift_code,
      country_code: country,
      document_number: doc_num,
      sanctions: @repo.active_sanctions
    )

    @repo.record_screening_log(
      'referenceId' => payload['referenceId'] || payload['transactionId'] || 'SCREEN',
      'userId' => payload['userId'],
      'beneficiaryName' => beneficiary,
      'swiftCode' => swift_code,
      'countryCode' => country,
      'amountVnd' => payload['amountVnd'].to_i,
      'decision' => result[:decision],
      'riskScore' => result[:riskScore],
      'matchedEntry' => result[:matchedEntry]
    )

    if result[:decision] == 'REVIEW' && payload['userId'] && (payload['referenceId'] || payload['transactionId'])
      begin
        @repo.create_case(
          transaction_id: (payload['referenceId'] || payload['transactionId']).to_s,
          customer_id: payload['userId'].to_s,
          reason: result[:reason] || 'SWIFT Compliance Hold',
          sla_hours: 24,
          actor_id: 'aml-swift-screening',
          risk_score: result[:riskScore],
          source_channel: 'SWIFT_REMITTANCE',
          snapshot: payload
        )
      rescue StandardError
        nil
      end
    end

    result
  end

  def evaluate_transaction_event(raw_event)
    event = raw_event['payload'].is_a?(Hash) ? raw_event['payload'] : raw_event
    status = event['status'].to_s.upcase
    return { skipped: true } unless status == 'SUCCESS'

    tx_id = event['transactionId'].to_s
    user_id = (event['sourceUserId'] || event['targetUserId'] || '').to_s
    target_user_id = event['targetUserId'].to_s
    amount = event['amount'].to_f.round
    return { skipped: true } if tx_id.empty? || user_id.empty? || amount <= 0

    matched_rules = []
    risk_score = 0

    if amount >= AmlEngine::PCRT_THRESHOLD_VND
      matched_rules << "Giao dich gia tri lon #{amount} VND >= 400.000.000 VND (Luat PCRT 2022)"
      risk_score = [risk_score, 80].max
    end

    if amount < AmlEngine::PCRT_THRESHOLD_VND && amount >= 100_000_000
      win = track_24h_window(user_id, tx_id, amount)
      if win[:count] >= 3 && win[:total] >= AmlEngine::PCRT_THRESHOLD_VND
        matched_rules << "Phat hien Structuring/Smurfing: #{win[:count]} giao dich tong #{win[:total]} VND trong 24h"
        risk_score = [risk_score, 90].max
      end
    end

    if !target_user_id.empty? && @repo.record_edge_and_detect_cycle(
      from_user_id: user_id, to_user_id: target_user_id, amount: amount, transaction_id: tx_id
    )
      matched_rules << "Phat hien chuyen tien vong tron (Graph cycle) qua MongoDB $graphLookup"
      risk_score = [risk_score, 95].max
    end

    return { triggered: false, transactionId: tx_id } if matched_rules.empty?

    begin
      created = @repo.create_case(
        transaction_id: tx_id,
        customer_id: user_id,
        reason: matched_rules.join(' | '),
        sla_hours: 24,
        actor_id: 'aml-kafka-rule-engine',
        risk_score: risk_score,
        source_channel: event['type'] || 'P2P',
        snapshot: event
      )
      { triggered: true, case: created }
    rescue StandardError => e
      { triggered: false, duplicate: true, message: e.message }
    end
  end

  def transition_with_side_effects(case_id:, next_status:, reason:, actor_id:)
    updated = @repo.transition_case(case_id: case_id, next_status: next_status, reason: reason, actor_id: actor_id)
    if %w[FROZEN RELEASED].include?(updated['status']) && updated['customerId']
      action = updated['status'] == 'FROZEN' ? 'freeze' : 'release'
      notify_wallet_aml_status(user_id: updated['customerId'], action: action, case_id: updated['id'], reason: reason)
    end
    updated
  end

  private

  def track_24h_window(user_id, tx_id, amount)
    return { count: 1, total: amount } unless @redis

    key = "aml:window:24h:#{user_id}"
    now_ms = (Time.now.to_f * 1000).to_i
    cutoff = now_ms - 86_400_000
    @redis.zremrangebyscore(key, '-inf', cutoff)
    @redis.zadd(key, now_ms, "#{tx_id}:#{amount}")
    @redis.expire(key, 86_400)
    entries = @redis.zrange(key, 0, -1)
    total = entries.sum { |e| e.split(':').last.to_i }
    { count: entries.size, total: total }
  rescue StandardError
    { count: 1, total: amount }
  end

  def notify_wallet_aml_status(user_id:, action:, case_id:, reason:)
    uri = URI.parse("#{@payment_service_url}/api/v1/internal/payments/polyglot/wallets/#{URI.encode_www_form_component(user_id)}/#{action}")
    req = Net::HTTP::Post.new(uri)
    req['Content-Type'] = 'application/json'
    req['X-Internal-Key'] = @internal_api_key
    req.body = JSON.generate({ caseId: case_id, reason: reason })

    http = Net::HTTP.new(uri.host, uri.port)
    http.open_timeout = 2
    http.read_timeout = 3
    http.request(req)
  rescue StandardError => e
    warn "[aml-compliance-service] Wallet #{action} bridge failed for user=#{user_id}: #{e.message}"
  end
end
