import { asyncHandler, sendData } from '../../shared/utils/http.js';

export function createMobileScansController(service) {
  return { read: asyncHandler(async (req, res) => sendData(res, await service.read(req.body))) };
}
