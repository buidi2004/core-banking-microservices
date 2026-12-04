import IORedis from 'ioredis';
import { Queue, Worker } from 'bullmq';
import { buildApp } from './app';
import { createCockroachPool, ensureCockroachSchema } from './infrastructure/cockroach';
import {
  CockroachRemittanceRepository,
  HttpAmlScreeningClient,
  HttpPaymentBridgeClient,
} from './infrastructure/repositories';

async function main() {
  const port = Number(process.env.HTTP_PORT || '8094');
  const cockroachUrl =
    process.env.COCKROACH_URL || 'postgres://root@cockroachdb:26257/ewallet_remittance_db?sslmode=disable';
  const redisHost = process.env.REDIS_HOST || 'redis';
  const redisPort = Number(process.env.REDIS_PORT || '6379');
  const paymentUrl = process.env.PAYMENT_SERVICE_URL || 'http://payment-service:8083';
  const amlUrl = process.env.AML_SERVICE_URL || 'http://aml-compliance-service:8095';
  const internalKey = process.env.INTERNAL_API_KEY || 'senhong-internal-chatbot-key-2026';

  const pool = createCockroachPool(cockroachUrl);
  for (let attempt = 1; attempt <= 15; attempt += 1) {
    try {
      await ensureCockroachSchema(pool);
      break;
    } catch (err) {
      if (attempt === 15) throw err;
      await new Promise((r) => setTimeout(r, 2000));
    }
  }

  const repo = new CockroachRemittanceRepository(pool);
  const paymentBridge = new HttpPaymentBridgeClient(paymentUrl, internalKey);
  const amlScreening = new HttpAmlScreeningClient(amlUrl, internalKey);

  const redisConn = new IORedis({ host: redisHost, port: redisPort, maxRetriesPerRequest: null });
  const swiftQueue = new Queue('swift-mt103-dispatch', { connection: redisConn });

  const worker = new Worker(
    'swift-mt103-dispatch',
    async (job) => {
      const { transferId } = job.data as { transferId: string };
      try {
        await repo.transitionTransferStatus({
          id: transferId,
          expectedFromStatuses: ['DEBITED'],
          toStatus: 'TRANSMITTED',
          actor: 'swift-bullmq-worker',
          note: 'Đã phát điện SWIFT MT103 lên mạng liên ngân hàng',
        });
      } catch {
        // Ignore if already settled/reversed concurrently.
      }
    },
    { connection: redisConn.duplicate() }
  );

  const app = buildApp({
    repo,
    paymentBridge,
    amlScreening,
    queue: {
      async enqueueTransmission(transferId: string) {
        await swiftQueue.add('transmit', { transferId }, { delay: 300, removeOnComplete: true });
      },
    },
  });

  const shutdown = async () => {
    await worker.close().catch(() => undefined);
    await swiftQueue.close().catch(() => undefined);
    await redisConn.quit().catch(() => undefined);
    await app.close().catch(() => undefined);
    await pool.end().catch(() => undefined);
    process.exit(0);
  };
  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);

  await app.listen({ host: '0.0.0.0', port });
  console.log(`fx-remittance-service listening on 0.0.0.0:${port} (CockroachDB)`);
}

main().catch((err) => {
  console.error('Fatal startup error:', err);
  process.exit(1);
});
