
require('dotenv').config();

const express = require('express');
const cors = require('cors');

const app = express();
const PORT = process.env.PORT || 3000;

// ==========================================
// CONFIGURACIÓN GENERAL
// ==========================================

app.use(cors());
app.use(express.json({ limit: '5mb' }));

const RESEND_API_KEY = process.env.RESEND_API_KEY;

const MAIL_FROM_ENV = (process.env.MAIL_FROM || '').trim();

const RESEND_SANDBOX_FROM = 'Mi Tiendita <onboarding@resend.dev>';

// ==========================================
// FUNCIÓN PARA ENVIAR CORREOS CON RESEND
// ==========================================

async function enviarPorResend({ to, subject, html, text }) {

  if (!RESEND_API_KEY) {
    throw new Error('Falta configurar RESEND_API_KEY en Render');
  }

  const fromAddress = MAIL_FROM_ENV || RESEND_SANDBOX_FROM;

  const payload = {
    from: fromAddress,
    to: [to],
    subject: subject,
    html: html || '',
    text: text || '',
  };

  const respuesta = await fetch('https://api.resend.com/emails', {
    method: 'POST',

    headers: {
      Authorization: `Bearer ${RESEND_API_KEY}`,
      'Content-Type': 'application/json',
    },

    body: JSON.stringify(payload),
  });

  const datos = await respuesta.json().catch(() => ({}));

  if (!respuesta.ok) {
    throw new Error(
      datos.message || `Error de Resend HTTP ${respuesta.status}`
    );
  }

  return {
    provider: 'resend',
    messageId: datos.id,
  };
}

// ==========================================
// RUTA PRINCIPAL
// ==========================================

app.get('/', (req, res) => {
  res.send('Mi Tiendita - Backend activo');
});

// ==========================================
// VERIFICAR ESTADO DEL SERVIDOR
// ==========================================

app.get('/api/salud', (req, res) => {

  res.json({
    success: true,

    mensaje: 'Servidor activo',

    gestopago: process.env.GESTOPAGO_TOKEN
      ? 'Token configurado'
      : 'Token no configurado',

    correo: RESEND_API_KEY
      ? 'Resend configurado'
      : 'Resend no configurado',
  });

});

// ==========================================
// ENVIAR CORREO DE COMPRA
// ==========================================

app.post('/api/enviar-correo', async (req, res) => {

  try {

    const recipientEmail = (req.body.recipientEmail || '').trim();

    const subject = (req.body.subject || '').trim();

    const html = req.body.html || '';

    const text = req.body.text || '';

    // Validar destinatario

    if (!recipientEmail) {

      return res.status(400).json({
        success: false,
        error: 'Falta el correo del destinatario',
      });

    }

    // Validar asunto

    if (!subject) {

      return res.status(400).json({
        success: false,
        error: 'Falta el asunto del correo',
      });

    }

    // Validar formato básico del correo

    const emailValido = /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(recipientEmail);

    if (!emailValido) {

      return res.status(400).json({
        success: false,
        error: 'El correo electrónico no es válido',
      });

    }

    // Enviar mediante Resend

    const resultado = await enviarPorResend({
      to: recipientEmail,
      subject,
      html,
      text,
    });

    console.log(
      'CORREO ENVIADO:',
      recipientEmail,
      resultado.messageId
    );

    return res.json({

      success: true,

      mensaje: 'Correo enviado correctamente',

      proveedor: resultado.provider,

      messageId: resultado.messageId,

    });

  } catch (error) {

    console.error('ERROR AL ENVIAR CORREO:', error);

    return res.status(500).json({

      success: false,

      error: error.message,

    });

  }

});

// ==========================================
// OBTENER PRODUCTOS DE GESTOPAGO
// ==========================================

app.get('/api/gestopago/productos', async (req, res) => {

  try {

    const token = process.env.GESTOPAGO_TOKEN;

    const baseUrl = process.env.GESTOPAGO_BASE_URL;

    if (!token || !baseUrl) {

      return res.status(500).json({

        success: false,

        error: 'Falta configurar GESTOPAGO_TOKEN o GESTOPAGO_BASE_URL',

      });

    }

    const url =
      `${baseUrl.replace(/\/$/, '')}/sistema/service/getProductList.do`;

    const respuesta = await fetch(url, {

      method: 'GET',

      headers: {

        Authorization: `Bearer ${token}`,

        Accept: 'application/json, application/xml, text/xml',

      },

    });

    const contenido = await respuesta.text();

    return res.status(respuesta.status).send(contenido);

  } catch (error) {

    console.error('ERROR DE GESTOPAGO:', error);

    return res.status(500).json({

      success: false,

      error: error.message,

    });

  }

});

// ==========================================
// RUTAS NO ENCONTRADAS
// ==========================================

app.use((req, res) => {

  res.status(404).json({

    success: false,

    error: 'Ruta no encontrada',

  });

});

// ==========================================
// INICIAR SERVIDOR
// ==========================================

app.listen(PORT, '0.0.0.0', () => {

  console.log(`Mi Tiendita backend activo en puerto ${PORT}`);

});
