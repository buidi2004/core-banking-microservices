# frozen_string_literal: true

require 'mongo'
require 'securerandom'
require 'time'
require_relative 'aml_engine'

class MongoAmlRepository
  SEED_SANCTIONS = [
    {
      'entryCode' => 'OFAC-SDN-001',
      'listSource' => 'OFAC_SDN',
      'riskLevel' => 'HIGH',
      'primaryName' => 'VIKTOR PETROV',
      'normalizedAliases' => ['viktor petrov', 'victor petrov', 'petrov v'],
      'documentNumbers' => ['P99887766'],
      'swiftCodes' => ['VTBRRUMM'],
      'country' => 'RU',
      'active' => true
    },
    {
      'entryCode' => 'PEP-VN-002',
      'listSource' => 'INTERNAL_WATCHLIST',
      'riskLevel' => 'HIGH',
      'primaryName' => 'SANCTION TEST ENTITY',
      'normalizedAliases' => ['sanction test entity', 'blocked beneficiary', 'blacklist test'],
      'documentNumbers' => ['079099999999'],
      'swiftCodes' => %w[BADBSWXX SANCTIONXX],
      'country' => 'KP',
      'active' => true
    },
    {
      'entryCode' => 'PEP-HIGH-003',
      'listSource' => 'EU_PEP',
      'riskLevel' => 'MEDIUM',
      'primaryName' => 'ALEXEI VOLKOV',
      'normalizedAliases' => ['alexei volkov', 'aleksei volkov'],
      'documentNumbers' => ['E44556677'],
      'swiftCodes' => ['SABRRUMM'],
      'country' => 'RU',
      'active' => true
    }
  ].freeze

  def initialize(client)
    @client = client
    @cases = @client[:aml_cases]
    @events = @client[:aml_case_events]
    @sanctions = @client[:aml_sanctions]
    @edges = @client[:aml_transfer_edges]
    @screening_logs = @client[:aml_screening_logs]
  end

  def ensure_indexes_and_seed!
    @cases.indexes.create_one({ transactionId: 1 })
    @cases.indexes.create_one({ status: 1, updatedAt: -1 })
    @cases.indexes.create_one({ slaDueAt: 1, status: 1 })
    @events.indexes.create_one({ caseId: 1, createdAt: 1 })
    @sanctions.indexes.create_one({ entryCode: 1 }, unique: true)
    @edges.indexes.create_one({ transactionId: 1 }, unique: true)
    @edges.indexes.create_one({ fromUserId: 1, occurredAt: -1 })
    @edges.indexes.create_one({ toUserId: 1, occurredAt: -1 })

    SEED_SANCTIONS.each do |doc|
      @sanctions.update_one(
        { 'entryCode' => doc['entryCode'] },
        { '$setOnInsert' => doc.merge('createdAt' => Time.now.utc) },
        upsert: true
      )
    end
  end

  def list_cases(status: nil)
    filter = {}
    filter['status'] = status.strip.upcase if status && !status.strip.empty?
    @cases.find(filter).sort(updatedAt: -1).limit(200).map { |doc| serialize_case(doc) }
  end

  def find_case(id)
    doc = @cases.find(_id: id).first
    doc ? serialize_case(doc) : nil
  end

  def list_events(case_id)
    raise ArgumentError, "AML case not found: #{case_id}" unless @cases.find(_id: case_id).first

    @events.find(caseId: case_id).sort(createdAt: 1).map { |doc| serialize_event(doc) }
  end

  def create_case(transaction_id:, customer_id:, reason:, sla_hours:, actor_id:, risk_score: 75, source_channel: 'P2P', snapshot: nil)
    raise ArgumentError, 'transactionId is required' if transaction_id.to_s.strip.empty?
    raise ArgumentError, 'reason is required' if reason.to_s.strip.empty?
    raise ArgumentError, 'actorId is required' if actor_id.to_s.strip.empty?

    existing_active = @cases.find(transactionId: transaction_id.strip, status: { '$ne' => 'CLOSED' }).first
    if existing_active
      raise StandardError, "An active AML case already exists for transaction #{transaction_id.strip}"
    end

    now = Time.now.utc
    case_id = SecureRandom.uuid
    hours = [sla_hours.to_i, 1].max
    case_doc = {
      '_id' => case_id,
      'transactionId' => transaction_id.strip,
      'customerId' => customer_id,
      'status' => 'OPEN',
      'reason' => reason.strip,
      'assignedTo' => nil,
      'createdBy' => actor_id.strip,
      'riskScore' => risk_score,
      'sourceChannel' => source_channel,
      'transactionSnapshot' => snapshot,
      'slaDueAt' => now + (hours * 3600),
      'createdAt' => now,
      'updatedAt' => now,
      'closedAt' => nil,
      'version' => 0
    }
    event_doc = {
      '_id' => SecureRandom.uuid,
      'caseId' => case_id,
      'actorId' => actor_id.strip,
      'action' => 'OPENED',
      'reason' => reason.strip,
      'createdAt' => now
    }

    with_tx do |session|
      @cases.insert_one(case_doc, session: session)
      @events.insert_one(event_doc, session: session)
    end
    serialize_case(case_doc)
  end

  def assign_case(case_id:, assignee_id:, reason:, actor_id:)
    raise ArgumentError, 'assigneeId is required' if assignee_id.to_s.strip.empty?
    raise ArgumentError, 'reason is required' if reason.to_s.strip.empty?

    doc = @cases.find(_id: case_id).first
    raise ArgumentError, "AML case not found: #{case_id}" unless doc
    raise StandardError, 'AML case is already closed' if doc['status'] == 'CLOSED'

    unless AmlEngine.valid_transition?(doc['status'], 'ASSIGNED')
      raise StandardError, "Invalid AML transition: #{doc['status']} -> ASSIGNED"
    end

    now = Time.now.utc
    update_doc = {
      '$set' => {
        'assignedTo' => assignee_id.strip,
        'status' => 'ASSIGNED',
        'updatedAt' => now
      },
      '$inc' => { 'version' => 1 }
    }
    event_doc = {
      '_id' => SecureRandom.uuid,
      'caseId' => case_id,
      'actorId' => actor_id,
      'action' => 'ASSIGNED',
      'reason' => reason.strip,
      'createdAt' => now
    }

    with_tx do |session|
      @cases.update_one({ _id: case_id }, update_doc, session: session)
      @events.insert_one(event_doc, session: session)
    end
    serialize_case(@cases.find(_id: case_id).first)
  end

  def transition_case(case_id:, next_status:, reason:, actor_id:)
    target = next_status.to_s.strip.upcase
    raise ArgumentError, "Unsupported AML status: #{target}" unless AmlEngine::VALID_TARGET_STATUSES.include?(target)
    raise ArgumentError, 'reason is required' if reason.to_s.strip.empty?

    doc = @cases.find(_id: case_id).first
    raise ArgumentError, "AML case not found: #{case_id}" unless doc
    raise StandardError, 'AML case is already closed' if doc['status'] == 'CLOSED'
    unless AmlEngine.valid_transition?(doc['status'], target)
      raise StandardError, "Invalid AML transition: #{doc['status']} -> #{target}"
    end

    now = Time.now.utc
    set_fields = { 'status' => target, 'updatedAt' => now }
    set_fields['closedAt'] = now if target == 'CLOSED'

    event_doc = {
      '_id' => SecureRandom.uuid,
      'caseId' => case_id,
      'actorId' => actor_id,
      'action' => target,
      'reason' => reason.strip,
      'createdAt' => now
    }

    with_tx do |session|
      @cases.update_one({ _id: case_id }, { '$set' => set_fields, '$inc' => { 'version' => 1 } }, session: session)
      @events.insert_one(event_doc, session: session)
    end
    serialize_case(@cases.find(_id: case_id).first)
  end

  def active_sanctions
    @sanctions.find(active: { '$ne' => false }).to_a
  end

  def record_screening_log(log_doc)
    @screening_logs.insert_one(log_doc.merge('_id' => SecureRandom.uuid, 'createdAt' => Time.now.utc))
  end

  def record_edge_and_detect_cycle(from_user_id:, to_user_id:, amount:, transaction_id:)
    return false if from_user_id.to_s.empty? || to_user_id.to_s.empty? || from_user_id == to_user_id

    @edges.update_one(
      { transactionId: transaction_id },
      {
        '$setOnInsert' => {
          'fromUserId' => from_user_id,
          'toUserId' => to_user_id,
          'amount' => amount.to_f,
          'transactionId' => transaction_id,
          'occurredAt' => Time.now.utc
        }
      },
      upsert: true
    )

    pipeline = [
      { '$match' => { 'fromUserId' => to_user_id } },
      {
        '$graphLookup' => {
          'from' => 'aml_transfer_edges',
          'startWith' => '$toUserId',
          'connectFromField' => 'toUserId',
          'connectToField' => 'fromUserId',
          'as' => 'hops',
          'maxDepth' => 3
        }
      },
      {
        '$match' => {
          '$or' => [
            { 'toUserId' => from_user_id },
            { 'hops.toUserId' => from_user_id }
          ]
        }
      },
      { '$limit' => 1 }
    ]
    @edges.aggregate(pipeline).any?
  end

  def overdue_cases
    @cases.find(
      status: { '$ne' => 'CLOSED' },
      slaDueAt: { '$lt' => Time.now.utc }
    ).sort(slaDueAt: 1).map { |doc| serialize_case(doc) }
  end

  private

  def with_tx
    session = @client.start_session
    session.with_transaction do
      yield session
    end
  ensure
    session&.end_session
  end

  def serialize_case(doc)
    {
      'id' => doc['_id'],
      'transactionId' => doc['transactionId'],
      'customerId' => doc['customerId'],
      'status' => doc['status'],
      'reason' => doc['reason'],
      'assignedTo' => doc['assignedTo'],
      'createdBy' => doc['createdBy'],
      'riskScore' => doc['riskScore'] || 0,
      'sourceChannel' => doc['sourceChannel'] || 'P2P',
      'slaDueAt' => iso_or_nil(doc['slaDueAt']),
      'createdAt' => iso_or_nil(doc['createdAt']),
      'updatedAt' => iso_or_nil(doc['updatedAt']),
      'closedAt' => iso_or_nil(doc['closedAt']),
      'version' => doc['version'] || 0
    }
  end

  def serialize_event(doc)
    {
      'id' => doc['_id'],
      'caseId' => doc['caseId'],
      'actorId' => doc['actorId'],
      'action' => doc['action'],
      'reason' => doc['reason'],
      'createdAt' => iso_or_nil(doc['createdAt'])
    }
  end

  def iso_or_nil(val)
    return nil if val.nil?

    val.respond_to?(:utc) ? val.utc.iso8601(3) : val.to_s
  end
end
