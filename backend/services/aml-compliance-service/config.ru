# frozen_string_literal: true

require_relative 'app'

repo, facade = AmlComplianceApp.build_default_facade
AmlComplianceApp.set :aml_repo, repo
AmlComplianceApp.set :aml_facade, facade
AmlComplianceApp.set :internal_api_key, ENV.fetch('INTERNAL_API_KEY', 'senhong-internal-chatbot-key-2026')

if ENV.fetch('KAFKA_ENABLED', 'true') == 'true'
  Thread.new do
    brokers = ENV.fetch('KAFKA_BOOTSTRAP_SERVERS', 'kafka:9092')
    topic = ENV.fetch('KAFKA_TX_TOPIC', 'banking.payment.transaction-lifecycle.v1')
    loop do
      begin
        config = {
          'bootstrap.servers' => brokers,
          'group.id' => 'aml-compliance-ruby-group',
          'auto.offset.reset' => 'latest'
        }
        consumer = Rdkafka::Config.new(config).consumer
        consumer.subscribe(topic)
        warn "[aml-compliance-service] Kafka consumer subscribed to #{topic}"
        consumer.each do |message|
          begin
            event = JSON.parse(message.payload)
            facade.evaluate_transaction_event(event)
          rescue StandardError => e
            warn "[aml-compliance-service] Error processing Kafka event: #{e.message}"
          end
        end
      rescue StandardError => e
        warn "[aml-compliance-service] Kafka consumer reconnecting: #{e.message}"
        sleep 5
      end
    end
  end
end

run AmlComplianceApp
