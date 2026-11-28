import { HttpError } from '../../shared/errors/HttpError.js';
import { parseDelivery } from './mobile-sync.domain.js';
import { createDeliveryRepository } from './mobile-sync.repository.js';

export function createMobileDeliveryMiddleware({ db, requireAuth }) {
  const repository = createDeliveryRepository(db);
  return (req, res, next) => {
    let delivery;
    try { delivery = parseDelivery(req.method, req.path, req.get('Idempotency-Key'), req.body); }
    catch (e) { return next(e); }
    if (!delivery) return next();
    return requireAuth()(req, res, (error) => {
      if (error) return next(error);
      try {
        const actor = `${req.auth.schoolId}:${req.auth.role}:${req.auth.sub}`;
        const receipt = repository.find(actor, delivery);
        if (receipt) {
          if (!repository.canReplay(req.auth, delivery)) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'No encontramos ese recurso para tu cuenta.');
          if (receipt.request_hash !== delivery.requestHash) throw new HttpError(409, 'IDEMPOTENCY_CONFLICT', 'Este envío ya se utilizó con otras respuestas. Revisa el registro guardado.');
          res.set('Idempotency-Replayed', 'true');
          return res.status(receipt.response_status).json(JSON.parse(receipt.response_json));
        }
        const send = res.json.bind(res);
        res.json = (value) => {
          if (res.statusCode >= 200 && res.statusCode < 300) repository.save(actor, delivery, res.statusCode, JSON.stringify(value));
          return send(value);
        };
        return next();
      } catch (e) { return next(e); }
    });
  };
}
