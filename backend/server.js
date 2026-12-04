require('dotenv').config();

const express = require('express');
const cors = require('cors');
const { XMLParser } = require('fast-xml-parser');

const app = express();

// ==========================================
// CONFIGURACIÓN GENERAL
// ==========================================

const PORT = process.env.PORT || 3000;
const BASE_URL = process.env.GESTOPAGO_BASE_URL;
const API_KEY = process.env.GESTOPAGO_API_KEY;

app.use(cors({
  origin: (origin, callback) => {
    if (!origin) return callback(null, true);

    const esLocal =
      /^http:\/\/localhost(:\d+)?$/.test(origin) ||
      /^http:\/\/127\.0\.0\.1(:\d+)?$/.test(origin);

    const origenesPermitidos = (process.env.FRONTEND_ORIGIN || '')
      .split(',')
      .map((origen) => origen.trim())
      .filter(Boolean);

    if (esLocal || origenesPermitidos.includes(origin)) {
      return callback(null, true);
    }

    return callback(new Error('Origen no permitido por CORS.'));
  },
}));

app.use(express.json({ limit: '1mb' }));

// ==========================================
// CONFIGURACIÓN DE GESTOPAGO
// ==========================================

let TOKEN = process.env.GESTOPAGO_TOKEN || '';
let ultimaRenovacion = 0;
let renovacionEnCurso = null;

let catalogoCache = null;
let fechaCatalogoCache = 0;

const DURACION_CACHE = 24 * 60 * 60 * 1000;

const parser = new XMLParser({
  ignoreAttributes: false,
  attributeNamePrefix: '@_',
  parseAttributeValue: true,
});

if (
  !BASE_URL ||
  !API_KEY ||
  !process.env.GESTOPAGO_DISTRIBUTOR_ID ||
  !process.env.GESTOPAGO_DEVICE_CODE ||
  !process.env.GESTOPAGO_PASSWORD
) {
  console.error('Faltan variables de configuración de GestoPago.');
  process.exit(1);
}

// ==========================================
// CONFIGURACIÓN DE CORREO (RESEND API)
// ==========================================

const resendApiKey = process.env.RESEND_API_KEY;
const mailFrom = process.env.MAIL_FROM || '"Mi Tiendita" <onboarding@resend.dev>';

// Límite de envíos: uno por minuto por IP.
const ultimosEnvios = new Map();
const INTERVALO_CORREO = 60 * 1000;

// ==========================================
// AUTENTICACIÓN GESTOPAGO
// ==========================================

async function renovarToken() {
  if (renovacionEnCurso) {
    return renovacionEnCurso;
  }

  renovacionEnCurso = (async () => {
    console.log('Solicitando autenticación a GestoPago...');

    const url = new URL(
      '/sistema/app/jwt-gp/authenticate/',
      BASE_URL
    );

    url.searchParams.set(
      'idDistribuidor',
      process.env.GESTOPAGO_DISTRIBUTOR_ID
    );

    url.searchParams.set(
      'codigoDispositivo',
      process.env.GESTOPAGO_DEVICE_CODE
    );

    url.searchParams.set(
      'password',
      process.env.GESTOPAGO_PASSWORD
    );

    const response = await fetch(url, {
      method: 'GET',
      headers: {
        'X-API-Key': API_KEY,
        Accept: 'application/json',
      },
    });

    const texto = await response.text();

    let resultado;

    try {
      resultado = JSON.parse(texto);
    } catch {
      throw new Error('Respuesta de autenticación no válida.');
    }

    if (!response.ok || resultado.success !== true) {
      throw new Error(
        `Autenticación rechazada. HTTP ${response.status}.`
      );
    }

    const token =
      resultado.token ||
      resultado.access_token ||
      resultado.jwt ||
      resultado.data?.token ||
      resultado.data?.access_token;

    if (!token || typeof token !== 'string') {
      throw new Error('No se recibió un token válido.');
    }

    TOKEN = token;
    ultimaRenovacion = Date.now();

    console.log('Token renovado correctamente.');

    return TOKEN;
  })();

  try {
    return await renovacionEnCurso;
  } finally {
    renovacionEnCurso = null;
  }
}

// ==========================================
// OBTENER TOKEN VIGENTE
// ==========================================

async function obtenerToken() {
  const veintitresHoras = 23 * 60 * 60 * 1000;

  if (
    !TOKEN ||
    ultimaRenovacion === 0 ||
    Date.now() - ultimaRenovacion >= veintitresHoras
  ) {
    return renovarToken();
  }

  return TOKEN;
}

// ==========================================
// VALIDAR XML DEL CATÁLOGO
// ==========================================

function procesarCatalogo(xml) {
  const data = parser.parse(xml);
  const respuesta = data.RESPONSE;

  if (!respuesta) {
    throw new Error('La respuesta no contiene RESPONSE.');
  }

  const mensaje = respuesta.MENSAJE || {};
  const codigo = String(mensaje.CODIGO ?? '');
  const texto = mensaje.TEXTO || '';

  const contenido = respuesta.PRODUCTOS?.producto;

  const productos = contenido == null
    ? []
    : Array.isArray(contenido)
      ? contenido
      : [contenido];

  const productosFormateados = productos.map((p) => ({
    servicio: p['@_servicio'],
    producto: p['@_producto'],
    idServicio: p['@_idServicio'],
    idProducto: p['@_idProducto'],
    idCatTipoServicio: p['@_idCatTipoServicio'],
    tipoFront: p['@_tipoFront'],
    hasDigitoVerificador: p['@_hasDigitoVerificador'],
    precio: p['@_precio'],
    showAyuda: p['@_showAyuda'],
    tipoReferencia: p['@_tipoReferencia'],
    legend: p.legend || '',
  }));

  return {
    success: productosFormateados.length > 0,
    codigo,
    mensaje: texto,
    totalProductos: productosFormateados.length,
    productos: productosFormateados,
  };
}

// ==========================================
// CONSULTAR CATÁLOGO GESTOPAGO
// ==========================================

async function consultarCatalogoProveedor() {
  let token = await obtenerToken();

  for (let intento = 0; intento < 2; intento++) {
    const response = await fetch(
      `${BASE_URL}/sistema/service/getProductList.do`,
      {
        method: 'GET',
        headers: {
          Authorization: `Bearer ${token}`,
          'X-API-Key': API_KEY,
          Accept: 'application/xml',
        },
      }
    );

    const contenido = await response.text();

    console.log('HTTP GestoPago:', response.status);

    if (!response.ok) {
      let errorProveedor = null;

      try {
        errorProveedor = JSON.parse(contenido);
      } catch {
        // La respuesta no era JSON.
      }

      if (
        response.status === 403 &&
        errorProveedor?.token === 'EXPIRED' &&
        intento === 0
      ) {
        console.log('Token expirado. Renovando...');
        token = await renovarToken();
        continue;
      }

      throw new Error(
        `Error del proveedor. HTTP ${response.status}.`
      );
    }

    return procesarCatalogo(contenido);
  }

  throw new Error('No se pudo consultar el catálogo.');
}

// ==========================================
// VALIDAR DISPOSITIVO CON VALIDATEME
// ==========================================

app.get('/api/validar', async (req, res) => {
  try {
    const token = await obtenerToken();

    const response = await fetch(
      `${BASE_URL}/sistema/service/validateMe.do`,
      {
        method: 'GET',
        headers: {
          Authorization: `Bearer ${token}`,
          'X-API-Key': API_KEY,
          Accept: 'application/xml',
        },
      }
    );

    const contenido = await response.text();

    console.log('HTTP validateMe:', response.status);
    console.log('Respuesta validateMe:', contenido);

    return res.status(response.ok ? 200 : response.status).json({
      success: response.ok,
      respuesta: contenido,
    });
  } catch (error) {
    console.error('Error validateMe:', error.message);

    return res.status(502).json({
      success: false,
      error: 'No fue posible validar el dispositivo.',
    });
  }
});

// ==========================================
// ESTADO DEL SERVIDOR
// ==========================================

app.get('/', (req, res) => {
  res.json({
    success: true,
    mensaje: 'Servidor GestoPago funcionando',
  });
});

// ==========================================
// CONSULTAR PRODUCTOS CON CACHÉ DE 24 HORAS
// ==========================================

app.get('/api/productos', async (req, res) => {
  try {
    const ahora = Date.now();

    if (
      catalogoCache &&
      ahora - fechaCatalogoCache < DURACION_CACHE
    ) {
      console.log('Catálogo obtenido desde caché.');
      return res.json(catalogoCache);
    }

    console.log('Consultando catálogo GestoPago...');

    const resultado = await consultarCatalogoProveedor();

    if (resultado.success) {
      catalogoCache = resultado;
      fechaCatalogoCache = Date.now();
    }

    return res.json(resultado);
  } catch (error) {
    console.error('Error de catálogo:', error.message);

    return res.status(502).json({
      success: false,
      error: 'No fue posible consultar GestoPago.',
    });
  }
});

// ==========================================
// ENVIAR CORREOS DESDE MI TIENDITA
// ==========================================

app.post('/api/enviar-correo', async (req, res) => {
  try {
    if (!resendApiKey) {
      return res.status(500).json({
        success: false,
        error: 'Falta configurar RESEND_API_KEY en el servidor.',
      });
    }

    const { recipientEmail, subject, html, text } = req.body;

    if (
      typeof recipientEmail !== 'string' ||
      !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(recipientEmail.trim())
    ) {
      return res.status(400).json({
        success: false,
        error: 'El correo del destinatario no es válido.',
      });
    }

    if (
      typeof subject !== 'string' ||
      !subject.trim() ||
      subject.length > 200
    ) {
      return res.status(400).json({
        success: false,
        error: 'El asunto del correo no es válido.',
      });
    }

    if (
      (typeof html !== 'string' || !html.trim()) &&
      (typeof text !== 'string' || !text.trim())
    ) {
      return res.status(400).json({
        success: false,
        error: 'El contenido del correo está vacío.',
      });
    }

    const ip = req.ip || req.socket.remoteAddress;
    const ahora = Date.now();
    const ultimoEnvio = ultimosEnvios.get(ip) || 0;

    if (ahora - ultimoEnvio < INTERVALO_CORREO) {
      return res.status(429).json({
        success: false,
        error: 'Espera un momento antes de enviar otro correo.',
      });
    }

    const payload = {
      from: mailFrom,
      to: [recipientEmail.trim()],
      subject: subject.trim(),
    };

    if (typeof html === 'string' && html.trim()) {
      payload.html = html;
    }
    if (typeof text === 'string' && text.trim()) {
      payload.text = text;
    }

    const controller = new AbortController();
    const timeoutId = setTimeout(() => controller.abort(), 15000);

    let respuestaResend;
    let datosResend;

    try {
      respuestaResend = await fetch('https://api.resend.com/emails', {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${resendApiKey}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify(payload),
        signal: controller.signal,
      });

      datosResend = await respuestaResend.json();
    } finally {
      clearTimeout(timeoutId);
    }

    if (!respuestaResend.ok) {
      console.error('Error de Resend:', datosResend);
      return res.status(502).json({
        success: false,
        error: datosResend?.message || 'No se pudo enviar el correo.',
      });
    }

    ultimosEnvios.set(ip, ahora);

    return res.json({
      success: true,
      id: datosResend.id,
      mensaje: 'Correo enviado correctamente.',
    });
  } catch (error) {
    if (error.name === 'AbortError') {
      console.error('Timeout al conectar con la API de correo.');
      return res.status(504).json({
        success: false,
        error: 'Tiempo de espera agotado al enviar el correo.',
      });
    }

    console.error('Error en /api/enviar-correo:', error);
    return res.status(500).json({
      success: false,
      error: 'Error interno al procesar el envío de correo.',
    });
  }
});

// ==========================================
// INICIAR SERVIDOR
// ==========================================

app.listen(PORT, () => {
  console.log(`Servidor corriendo en el puerto ${PORT}`);
});