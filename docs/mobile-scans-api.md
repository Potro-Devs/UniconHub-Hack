# Lectura móvil de hojas con Gemini

`POST /api/v1/mobile/scans/read`, bajo sesión docente (`Authorization: Bearer …`). No guarda imágenes ni resultados y no cambia el historial. Es un complemento de lectura; el docente confirma las respuestas antes de usar la captura existente de `/paper`.

```json
{
  "imageBase64": "…",
  "mimeType": "image/jpeg",
  "questionCount": 12,
  "anonymousCropConfirmed": true
}
```

JPEG o PNG, máximo 4 MB decodificados; 1 a 100 reactivos. El cliente debe recortar **sólo las respuestas**, excluyendo nombres, folios, códigos y demás identificadores. La confirmación no detecta datos personales automáticamente: quien captura debe comprobar el recorte antes de enviarlo. No se aceptan campos extra con identidades. Si no puede producirse un recorte anónimo, usar captura manual sin enviar la foto.

```json
{
  "data": {
    "answers": [{"position": 1, "optionLabel": "A", "confidence": 0.95}],
    "warnings": ["Lectura provisional: revisa cada respuesta y confirma antes de guardar."],
    "requiresTeacherConfirmation": true
  }
}
```

`optionLabel` puede ser `A`, `B`, `C`, `D` o `null` para una marca vacía, múltiple o incierta. La confianza es orientativa. El servidor exige exactamente todos los ordinales y descarta texto libre del proveedor. Nunca decide si una respuesta es correcta ni calcula dominio: esas reglas continúan en el módulo de captura.

La clave se lee de `config.ai` (`GEMINI_API_KEY`, `GEMINI_MODEL`) exclusivamente en el servidor. Sin clave: `503 SCAN_AI_UNAVAILABLE`; timeout: `504 SCAN_AI_TIMEOUT`; error/lectura inválida: `502 SCAN_AI_*`. El móvil conserva su captura local para reintentar y no debe marcarla como sincronizada sólo por haberla leído. Se usa un límite de 8 MB para este endpoint; el resto de la API mantiene 100 KB.

El adaptador usa [Gemini con imágenes inline y respuestas JSON estructuradas](https://ai.google.dev/gemini-api/docs/image-understanding), con un timeout de 30 segundos. Las pruebas inyectan un proveedor simulado; no consumen la API real. No se registran fotos, claves ni contenido del proveedor.
