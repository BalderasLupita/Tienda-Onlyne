require('dotenv').config();

const express = require('express');
const cors = require('cors');

const app = express();
const PORT = process.env.PORT || 3000;

app.use(cors());
app.use(express.json());

app.get('/', (req, res) => {
  res.json({
    mensaje: 'Backend de Mi Tiendita funcionando',
    estado: 'ok'
  });
});

app.get('/api/salud', (req, res) => {
  res.json({
    servidor: 'activo',
    gestopago: process.env.GESTOPAGO_TOKEN
      ? 'token configurado'
      : 'token pendiente',
    paypal: 'sandbox pendiente de configurar'
  });
});

// Consulta el catálogo de GestoPago.
app.get('/api/gestopago/productos', async (req, res) => {
  const token = process.env.GESTOPAGO_TOKEN;
  const baseUrl = process.env.GESTOPAGO_BASE_URL;

  if (!token || !baseUrl) {
    return res.status(503).json({
      error: 'Falta configurar la conexión de GestoPago en .env'
    });
  }

  try {
    const respuesta = await fetch(
      `${baseUrl}/sistema/service/getProductList.do`,
      {
        method: 'GET',
        headers: {
          Authorization: `Bearer ${token}`,
          Accept: 'application/json, application/xml, text/xml'
        },
        signal: AbortSignal.timeout(20000)
      }
    );

    const contenido = await respuesta.text();

    if (!respuesta.ok) {
      console.error('GestoPago respondió con HTTP', respuesta.status);
      return res.status(502).json({
        error: 'GestoPago rechazó la consulta',
        estadoHTTP: respuesta.status
      });
    }

    res.type(
      respuesta.headers.get('content-type') || 'text/plain'
    ).send(contenido);
  } catch (error) {
    console.error('Error consultando GestoPago:', error.message);
    res.status(502).json({
      error: 'No fue posible consultar el catálogo de GestoPago'
    });
  }
});

app.listen(PORT, '127.0.0.1', () => {
  console.log(`Mi Tiendita backend activo en http://127.0.0.1:${PORT}`);
});
