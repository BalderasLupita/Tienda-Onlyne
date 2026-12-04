require('dotenv').config();

const express = require('express');
const cors = require('cors');

const app = express();
const PORT = process.env.PORT || 3000;

// --------------------------------------------------
// CONFIGURACIÓN GENERAL
// --------------------------------------------------

app.use(cors());
app.use(express.json({ limit: '5mb' }));

// --------------------------------------------------
// CONFIGURACIÓN DE CORREO (RESEND API)
// --------------------------------------------------

const RESEND_API_KEY = process.env.RESEND_API_KEY;
const MAIL_FROM = process.env.MAIL_FROM || 'Mi Tiendita <onboarding@resend.dev>';

async function enviarConResend({ to, subject, html, text }) {
  if (!RESEND_API_KEY) {
    throw new Error('Falta configurar RESEND_API_KEY en el servidor');
  }

  const payload = {
    from: MAIL_FROM,
    to: Array.isArray(to) ? to : [to],
    subject,
  };

  if (typeof html === 'string' && html.trim()) {
    payload.html = html;
  }

  if (typeof text === 'string' && text.trim()) {
    payload.text = text;
  }

  const controller = new AbortController();
  const timeoutId = setTimeout(() => controller.abort(), 15000);

  try {
    const respuesta = await fetch('https://api.resend.com/emails', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${RESEND_API_KEY}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(payload),
      signal: controller.signal,
    });

    const datos = await respuesta.json().catch(() => ({}));

    if (!respuesta.ok) {
      const error = new Error(datos.message || `Error de Resend (HTTP ${respuesta.status})`);
      error.statusCode = respuesta.status;
      error.details = datos;
      throw error;
    }

    return datos;
  } finally {
    clearTimeout(timeoutId);
  }
}

// --------------------------------------------------
// RUTA PRINCIPAL
// --------------------------------------------------

app.get('/', (req, res) => {
  res.send('Mi Tiendita - Backend activo');
});

// --------------------------------------------------
// COMPROBAR ESTADO DEL SERVIDOR
// --------------------------------------------------

app.get('/api/salud', (req, res) => {
  res.json({
    success: true,
    mensaje: 'Servidor activo',
    gestopago: process.env.GESTOPAGO_TOKEN
      ? 'Token configurado'
      : 'Token no configurado',
    correo: RESEND_API_KEY
      ? 'Resend configurado'
      : 'Correo no configurado'
  });
});

// --------------------------------------------------
// VERIFICAR CONFIGURACIÓN DE CORREO
// --------------------------------------------------

app.get('/api/correo/verificar', async (req, res) => {
  try {
    if (!RESEND_API_KEY) {
      return res.status(500).json({
        success: false,
        error: 'Falta configurar RESEND_API_KEY en el servidor'
      });
    }

    const respuesta = await fetch('https://api.resend.com/domains', {
      method: 'GET',
      headers: {
        Authorization: `Bearer ${RESEND_API_KEY}`,
      },
    });

    if (!respuesta.ok) {
      const datos = await respuesta.json().catch(() => ({}));
      return res.status(502).json({
        success: false,
        error: datos.message || `Error al verificar Resend (HTTP ${respuesta.status})`
      });
    }

    console.log('Conexión con Resend verificada');

    res.json({
      success: true,
      mensaje: 'Conexión con Resend establecida correctamente'
    });
  } catch (error) {
    console.error('ERROR AL VERIFICAR RESEND:', error);

    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// --------------------------------------------------
// ENVIAR CORREO
// --------------------------------------------------

app.post('/api/enviar-correo', async (req, res) => {
  try {
    const {
      recipientEmail,
      subject,
      html,
      text
    } = req.body;

    if (!recipientEmail || typeof recipientEmail !== 'string') {
      return res.status(400).json({
        success: false,
        error: 'Falta el correo del destinatario'
      });
    }

    if (!subject || typeof subject !== 'string') {
      return res.status(400).json({
        success: false,
        error: 'Falta el asunto del correo'
      });
    }

    const resultado = await enviarConResend({
      to: recipientEmail.trim(),
      subject: subject.trim(),
      html: html || '',
      text: text || ''
    });

    console.log('Correo enviado correctamente:', resultado.id);

    res.json({
      success: true,
      mensaje: 'Correo enviado correctamente',
      messageId: resultado.id
    });
  } catch (error) {
    console.error('ERROR COMPLETO AL ENVIAR CORREO:', error);

    if (error.name === 'AbortError') {
      return res.status(504).json({
        success: false,
        error: 'Tiempo de espera agotado al conectar con Resend'
      });
    }

    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// --------------------------------------------------
// OBTENER PRODUCTOS DE GESTOPAGO
// --------------------------------------------------

app.get('/api/gestopago/productos', async (req, res) => {
  try {
    const token = process.env.GESTOPAGO_TOKEN;
    const baseUrl = process.env.GESTOPAGO_BASE_URL;

    if (!token || !baseUrl) {
      return res.status(500).json({
        success: false,
        error: 'Falta configurar GESTOPAGO_TOKEN o GESTOPAGO_BASE_URL'
      });
    }

    const url = `${baseUrl.replace(/\/$/, '')}/sistema/service/getProductList.do`;

    const respuesta = await fetch(url, {
      method: 'GET',
      headers: {
        Authorization: `Bearer ${token}`,
        Accept: 'application/json, application/xml, text/xml'
      }
    });

    const contenido = await respuesta.text();

    console.log('Respuesta de GestoPago:', respuesta.status);

    res.status(respuesta.status).send(contenido);
  } catch (error) {
    console.error('ERROR DE GESTOPAGO:', error);

    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// --------------------------------------------------
// MANEJO DE RUTAS NO ENCONTRADAS
// --------------------------------------------------

app.use((req, res) => {
  res.status(404).json({
    success: false,
    error: 'Ruta no encontrada'
  });
});

// --------------------------------------------------
// INICIAR SERVIDOR
// --------------------------------------------------

app.listen(PORT, '0.0.0.0', () => {
  console.log('--------------------------------------');
  console.log('Mi Tiendita backend activo');
  console.log(`Servidor: http://127.0.0.1:${PORT}`);
  console.log(`Salud: http://127.0.0.1:${PORT}/api/salud`);
  console.log(`Correo: http://127.0.0.1:${PORT}/api/correo/verificar`);
  console.log('--------------------------------------');
});