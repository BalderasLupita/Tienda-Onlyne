
require('dotenv').config();

const express = require('express');
const cors = require('cors');
const nodemailer = require('nodemailer');

const app = express();
const PORT = process.env.PORT || 3000;

// --------------------------------------------------
// CONFIGURACIÓN GENERAL
// --------------------------------------------------

app.use(cors());
app.use(express.json({ limit: '5mb' }));

// --------------------------------------------------
// CONFIGURACIÓN DE GMAIL
// --------------------------------------------------

const transporter = nodemailer.createTransport({
  // IP obtenida mediante nslookup y cuya conexión
  // al puerto 587 fue comprobada.
  host: '142.250.115.109',
  port: 587,
  secure: false,

  auth: {
    user: process.env.MAIL_USER,
    pass: process.env.MAIL_PASS
  },

  // Mantiene la validación TLS usando el dominio de Gmail.
  tls: {
    servername: 'smtp.gmail.com',
    minVersion: 'TLSv1.2'
  },

  connectionTimeout: 30000,
  greetingTimeout: 30000,
  socketTimeout: 60000
});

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
    correo: process.env.MAIL_USER
      ? 'Correo configurado'
      : 'Correo no configurado'
  });
});

// --------------------------------------------------
// VERIFICAR CONEXIÓN CON GMAIL
// Esta ruta NO envía ningún correo.
// --------------------------------------------------

app.get('/api/correo/verificar', async (req, res) => {
  try {
    await transporter.verify();

    console.log('Conexión con Gmail verificada');

    res.json({
      success: true,
      mensaje: 'Conexión con Gmail establecida correctamente'
    });

  } catch (error) {
    console.error('ERROR COMPLETO DE GMAIL:', error);

    res.status(500).json({
      success: false,
      error: error.message,
      codigo: error.code || null,
      comando: error.command || null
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

    if (!recipientEmail) {
      return res.status(400).json({
        success: false,
        error: 'Falta el correo del destinatario'
      });
    }

    if (!subject) {
      return res.status(400).json({
        success: false,
        error: 'Falta el asunto del correo'
      });
    }

    const resultado = await transporter.sendMail({
      from: {
        name: 'Mi Tiendita',
        address: process.env.MAIL_FROM || process.env.MAIL_USER
      },

      to: recipientEmail,
      subject: subject,
      text: text || '',
      html: html || ''
    });

    console.log('Correo enviado correctamente:', resultado.messageId);

    res.json({
      success: true,
      mensaje: 'Correo enviado correctamente',
      messageId: resultado.messageId
    });

  } catch (error) {
    console.error('ERROR COMPLETO AL ENVIAR CORREO:', error);

    res.status(500).json({
      success: false,
      error: error.message,
      codigo: error.code || null,
      comando: error.command || null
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

app.listen(PORT, '127.0.0.1', () => {
  console.log('--------------------------------------');
  console.log('Mi Tiendita backend activo');
  console.log(`Servidor: http://127.0.0.1:${PORT}`);
  console.log(`Salud: http://127.0.0.1:${PORT}/api/salud`);
  console.log(`Correo: http://127.0.0.1:${PORT}/api/correo/verificar`);
  console.log('--------------------------------------');
});
