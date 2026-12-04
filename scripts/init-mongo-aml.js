// MongoDB 7 schema & indexes for aml-compliance-service (Ruby, :8095)
const amlDb = db.getSiblingDB('ewallet_aml_db');

amlDb.createCollection('aml_cases');
amlDb.aml_cases.createIndex({ transactionId: 1 });
amlDb.aml_cases.createIndex({ status: 1, updatedAt: -1 });
amlDb.aml_cases.createIndex({ customerId: 1, status: 1 });
amlDb.aml_cases.createIndex({ slaDueAt: 1, status: 1 });

amlDb.createCollection('aml_case_events');
amlDb.aml_case_events.createIndex({ caseId: 1, createdAt: 1 });

amlDb.createCollection('aml_sanctions');
amlDb.aml_sanctions.createIndex(
  { primaryName: 'text', normalizedAliases: 'text', swiftCodes: 'text', country: 'text' },
  { name: 'idx_sanctions_text' }
);
amlDb.aml_sanctions.createIndex({ entryCode: 1 }, { unique: true });

amlDb.createCollection('aml_transfer_edges');
amlDb.aml_transfer_edges.createIndex({ fromUserId: 1, occurredAt: -1 });
amlDb.aml_transfer_edges.createIndex({ toUserId: 1, occurredAt: -1 });
amlDb.aml_transfer_edges.createIndex({ transactionId: 1 }, { unique: true });
amlDb.aml_transfer_edges.createIndex({ occurredAt: 1 }, { expireAfterSeconds: 2592000 });

amlDb.createCollection('aml_screening_logs');
amlDb.aml_screening_logs.createIndex({ referenceId: 1, createdAt: -1 });

const seedSanctions = [
  {
    entryCode: 'OFAC-SDN-001',
    listSource: 'OFAC_SDN',
    riskLevel: 'HIGH',
    primaryName: 'VIKTOR PETROV',
    normalizedAliases: ['viktor petrov', 'victor petrov', 'petrov v'],
    documentNumbers: ['P99887766'],
    swiftCodes: ['VTBRRUMM'],
    country: 'RU',
    active: true,
    createdAt: new Date()
  },
  {
    entryCode: 'PEP-VN-002',
    listSource: 'INTERNAL_WATCHLIST',
    riskLevel: 'HIGH',
    primaryName: 'SANCTION TEST ENTITY',
    normalizedAliases: ['sanction test entity', 'blocked beneficiary', 'blacklist test'],
    documentNumbers: ['079099999999'],
    swiftCodes: ['BADBSWXX', 'SANCTIONXX'],
    country: 'KP',
    active: true,
    createdAt: new Date()
  },
  {
    entryCode: 'PEP-HIGH-003',
    listSource: 'EU_PEP',
    riskLevel: 'MEDIUM',
    primaryName: 'ALEXEI VOLKOV',
    normalizedAliases: ['alexei volkov', 'aleksei volkov'],
    documentNumbers: ['E44556677'],
    swiftCodes: ['SABRRUMM'],
    country: 'RU',
    active: true,
    createdAt: new Date()
  }
];

for (const doc of seedSanctions) {
  amlDb.aml_sanctions.updateOne(
    { entryCode: doc.entryCode },
    { $setOnInsert: doc },
    { upsert: true }
  );
}
print('Initialized ewallet_aml_db collections and sanction watchlist');
