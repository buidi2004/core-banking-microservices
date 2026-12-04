# frozen_string_literal: true

require 'time'

module AmlEngine
  ALLOWED_TRANSITIONS = {
    'OPEN' => %w[ASSIGNED INVESTIGATING FROZEN],
    'ASSIGNED' => %w[INVESTIGATING FROZEN],
    'INVESTIGATING' => %w[FROZEN RELEASED CLOSED],
    'FROZEN' => %w[RELEASED CLOSED],
    'RELEASED' => %w[CLOSED],
    'CLOSED' => []
  }.freeze

  VALID_TARGET_STATUSES = %w[INVESTIGATING FROZEN RELEASED CLOSED].freeze
  PCRT_THRESHOLD_VND = 400_000_000
  HIGH_RISK_COUNTRIES = %w[KP IR SY].freeze

  module_function

  def normalize_text(raw)
    return '' if raw.nil?

    s = raw.to_s.tr('đĐ', 'dD').unicode_normalize(:nfkd)
    s.gsub(/\p{Mn}/, '').downcase.gsub(/[^a-z0-9\s]/, ' ').gsub(/\s+/, ' ').strip
  end

  def valid_transition?(from_status, to_status)
    ALLOWED_TRANSITIONS.fetch(from_status.to_s.upcase, []).include?(to_status.to_s.upcase)
  end

  def evaluate_sanction_match(beneficiary_name:, swift_code:, country_code:, document_number: nil, sanctions: [])
    norm_name = normalize_text(beneficiary_name)
    norm_swift = swift_code.to_s.strip.upcase
    norm_country = country_code.to_s.strip.upcase
    norm_doc = document_number.to_s.strip.upcase

    sanctions.each do |entry|
      next unless entry['active'] != false

      aliases = Array(entry['normalizedAliases']).map { |a| normalize_text(a) }
      aliases << normalize_text(entry['primaryName'])
      swifts = Array(entry['swiftCodes']).map { |c| c.to_s.strip.upcase }
      docs = Array(entry['documentNumbers']).map { |d| d.to_s.strip.upcase }

      name_hit = !norm_name.empty? && aliases.any? { |a| !a.empty? && (norm_name == a || norm_name.include?(a) || a.include?(norm_name)) }
      swift_hit = !norm_swift.empty? && swifts.include?(norm_swift)
      doc_hit = !norm_doc.empty? && docs.include?(norm_doc)

      next unless name_hit || swift_hit || doc_hit

      risk_level = entry['riskLevel'].to_s.upcase
      decision = risk_level == 'MEDIUM' ? 'REVIEW' : 'BLOCK'
      return {
        decision: decision,
        riskScore: decision == 'BLOCK' ? 98 : 70,
        matchedEntry: entry['entryCode'],
        listSource: entry['listSource'],
        reason: "Trung khop danh sach kiem soat #{entry['listSource']} (#{entry['entryCode']}): #{entry['primaryName']}"
      }
    end

    if HIGH_RISK_COUNTRIES.include?(norm_country)
      return {
        decision: 'REVIEW',
        riskScore: 72,
        matchedEntry: "COUNTRY-#{norm_country}",
        listSource: 'FATF_HIGH_RISK',
        reason: "Quoc gia thu huong #{norm_country} thuoc dien giam sat tang cuong AML/CFT"
      }
    end

    { decision: 'CLEAR', riskScore: 5, matchedEntry: nil, listSource: nil, reason: nil }
  end
end
