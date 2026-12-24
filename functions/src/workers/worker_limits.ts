/**
 * What a worker may use during the free pilot: the limits of the Professional
 * plan. Module M17 reads them from the plan of each worker instead. The app
 * tests against packages/contracts/worker_limits.json.
 */
export const WORKER_LIMITS = { services: 3, radiusKm: 20, photos: 20 } as const;
