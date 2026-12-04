require('dotenv').config();

const express = require('express');
const cors = require('cors');
const nodemailer = require('nodemailer');

const app = express();
const PORT = process.env.PORT || 3000;

app.use(cors());
app.use(express.json({ limit: '5mb' }));

const RESEND_API_KEY = process.env.RESEND_API_KEY;
const MAIL_FROM_ENV = (process.env.MAIL_FROM || '').trim();
const RESEND_SANDBOX_FROM = 'Mi Tiendita <onboarding@resend.dev>';
const RESEND_OWNER_EMAIL = 'ledesmajahir948@gmail.com';

const transporter = process.env.MAIL_USER && process.env.MAIL_PASS
  ? nodemailer.createTransport({
      host: 'smtp.gmail.com',
      port: 587,
      secure: false,
      auth: {
        user: process.env.MAIL_USER,
        pass: process.env.MAIL_PASS,
      },
      tls: {
        servername: 'smtp.gmail.com',
        minVersion: 'TLSv1.2',
      },
      connectionTimeout: 15000,
      greetingTimeout: 15000,
      socketTimeout: 20000,
    })
  : null;

async function enviarPorResend({ to, subject, html, text }) {
  if (!RESEND_API_KEY) {
    throw new Error('Falta RESEND_API_KEY');
  }

  const fromAddress =
    MAIL_FROM_ENV && !MAIL_FROM_ENV.toLowerCase().endsWith('@gmail.com')
      ? MAIL_FROM_ENV
      : RESEND_SANDBOX_FROM;

  const payload = {
    from: fromAddress,
    to: [to],
    subject,
  };

  if (typeof html === 'string' && html.trim()) {
    payload.html = html;
  }
  if (typeof text === 'string' && text.trim()) {
    payload.text = text;
  }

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
    throw new Error(datos.message || `Resend HTTP ${respuesta.status}`);
  }

  return { provider: 'resend', messageId: datos.id };
}

async function enviarPorGmailSmtp({ to, subject, html, text }) {
  if (!transporter) {
    throw new Error('Falta MAIL_USER o MAIL_PASS');
  }

  const fromAddress = MAIL_FROM_ENV || process.env.MAIL_USER;
  const info = await transporter.sendMail({
    from: `"Mi Tiendita" <${fromAddress}>`,
    to,
    subject,
    text: text || '',
    html: html || '',
  });

  return { provider: 'gmail-smtp', messageId: info.messageId };
}

app.get('/', (req, res) => {
  res.send('Mi Tiendita - Backend activo');
});

app.get('/api/salud', (req, res) => {
  res.json({
    success: true,
    mensaje: 'Servidor activo',
    gestopago: process.env.GESTOPAGO_TOKEN ? 'Token configurado' : 'Token no configurado',
    correo: RESEND_API_KEY || transporter ? 'Configurado' : 'No configurado',
  });
});

app.post('/api/enviar-correo', async (req, res) => {
  try {
    const recipientEmail = (req.body.recipientEmail || '').trim();
    const subject = (req.body.subject || '').trim();
    const html = req.body.html || '';
    const text = req.body.text || '';

    if (!recipientEmail) {
      return res.status(400).json({
        success: false,
        error: 'Falta el correo del destinatario',
      });
    }

    if (!subject) {
      return res.status(400).json({
        success: false,
        error: 'Falta el asunto del correo',
      });
    }

    const esCorreoPrincipal = recipientEmail.toLowerCase() === RESEND_OWNER_EMAIL;

    if (esCorreoPrincipal && RESEND_API_KEY) {
      const resultado = await enviarPorResend({ to: recipientEmail, subject, html, text });
      return res.json({
        success: true,
        mensaje: 'Correo enviado correctamente',
        proveedor: resultado.provider,
        messageId: resultado.messageId,
      });
    }

    try {
      const resultado = await enviarPorGmailSmtp({ to: recipientEmail, subject, html, text });
      return res.json({
        success: true,
        mensaje: 'Correo enviado correctamente',
        proveedor: resultado.provider,
        messageId: resultado.messageId,
      });
    } catch (smtpError) {
      if (RESEND_API_KEY) {
        const resultado = await enviarPorResend({ to: recipientEmail, subject, html, text });
        return res.json({
          success: true,
          mensaje: 'Correo enviado correctamente',
          proveedor: resultado.provider,
          messageId: resultado.messageId,
        });
      }
      throw smtpError;
    }
  } catch (error) {
    console.error('ERROR AL ENVIAR CORREO:', error);
    return res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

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

    const url = `${baseUrl.replace(/\/$/, '')}/sistema/service/getProductList.do`;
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

app.use((req, res) => {
  res.status(404).json({
    success: false,
    error: 'Ruta no encontrada',
  });
});

app.listen(PORT, '0.0.0.0', () => {
  console.log(`Mi Tiendita backend activo en puerto ${PORT}`);
});