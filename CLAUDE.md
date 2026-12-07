# Monedas – Sistema de retiro de monedas

App web (una sola página) para cargar vendedores de monedas, armar la ruta de retiro por cercanía y marcar retirados. Se usa desde el celular como acceso directo. Todo el texto de la app está en español (Argentina).

## Archivos
- `index.html`: toda la app (HTML, CSS y JS juntos). Sin build ni dependencias locales.
- `sw.js`: service worker para que funcione sin internet (app, librerías y mapa ya visto).
- `manifest.webmanifest` + `icons/`: logo del acceso directo (`icons/icon.svg` es la fuente).
- `form.html`: formulario público del link para vendedores (no entra al panel). Inserta directo en `vendedores`.

## Pantalla
Pantalla tipo app: encabezado y barra fijos, solo se desplaza `<main>`. Con el teclado abierto (o un campo con foco, por si el iPhone no avisa el tamaño) se activa `body.teclado`: total y Guardar pasan arriba, debajo del encabezado, se esconde la barra de pestañas y `body` se achica a `visualViewport`. La versión se ve en Configuración (`#verApp`). En el celular el mapa se mueve con dos dedos. Cuatro pestañas (`tab()`): **Caja** (plata, ganancia, kilos sin vender y movimientos), **Ruta** (próxima parada, armar ruta, mapa), **Cargar** (formulario con total y Guardar fijos abajo) y **Vendedores** (buscador, filtro Pendientes/Retirados/Todos, tarjetas compactas que se abren con la flechita).

## Cómo funciona
- Datos en Supabase, tabla `vendedores` (nombre, apellido, telefono, direccion, localidad, dia, hora, monedas{tipo:cantidad}, coord{lat,lon}, orden, retirado). Orden 999 = fuera de ruta.
- Copia local en `localStorage` (`vendedores`) + cola de cambios (`cola`) que se sube con `sincronizar()` cuando hay internet. Los vendedores cargados sin internet usan id `tmp-...` hasta subirse.
- Configuración en `localStorage` (`config`): origen (`dir` o `gps`), dirección/localidad de salida, coord, radio del modo automático, logo propio.
- Ruta: vecino más cercano desde el punto de salida (`armarRuta`). Con salida GPS, `origen()` pide la ubicación del momento (`posActual(true)`), no la última guardada: el iPhone frena el GPS en segundo plano. `iniciarGPS()` lo reactiva al volver a la app.
- Direcciones con Nominatim (OpenStreetMap), recorrido en el mapa con OSRM, mapa con Leaflet. Esquinas ("A y B", "A esquina B", "A / B"): `buscarEsquina()` usa Overpass (nodo compartido por las dos calles, cerca del centro de la localidad; si no, en toda la zona solo si hay una única esquina) y de respaldo el dibujo de cada calle de Nominatim (`cruceDeCalles`). "… en Rosario" al final de la dirección cambia la localidad (`separarLocalidad`).
- Google Maps: los botones Maps son links `mapsLink(v)` (google.com/maps/dir, en auto) que se tocan con el dedo, para que el iPhone abra la app de Google Maps y no el mapa web.
- Precios de compra: `PRECIOS` en `index.html` son los originales; se cambian en Configuración (`cfg.precios`, `precio(k)`). Al cambiarlos, los vendedores ya retirados guardan el precio con que se les pagó en `monedas._precios` (`precioEn(m, k)`), así "Ya pagado" no cambia. `calcularDesdeKilo()` llena "Pagás $" desde un precio por kilo de compra (`cfg.compraKg`, plateadas aparte `cfg.compraKgPlat`) × gramos de cada moneda. Localidades: `LOCALIDADES`.
- Enter pasa al campo siguiente (nombre, apellido, teléfono, localidad, dirección, cada moneda, Guardar). Pensado para iPad y compu (teclado con Enter); en iPhone las cantidades usan el teclado numérico grande (`inputmode=numeric`), que no tiene Enter.
- Compra por unidad, venta por kilo: `cfg.ventaKg` es lo que te pagan el kilo (precio general, en Configuración); las plateadas pueden tener su propio precio (`cfg.ventaKgPlat`). `precioKg(k)` y `ventaDeMonedas(m)` calculan la venta por tipo. `lineaKilos(m)` arma "≈ kg · te sale $/kg · te quedan $"; se ve en cada vendedor, la próxima parada y el formulario de carga.
- Peso: gramos por unidad en `PESOS` (cambiables en Configuración, `cfg.pesos`; `pesoDe(k)`). `kilosDe(v)` da los kilos de un vendedor; se muestran en la tarjeta, la próxima parada, el formulario (`#kgForm`) y el total por retirar en Ruta (`#stKg`).
- Caja (pestaña propia "Caja" en la barra de abajo, con la lista de movimientos a la vista): tabla `movimientos` en Supabase (crear con `supabase/movimientos.sql`). Tipos: capital, retiro, ajuste, compra (se crea sola al marcar Retirado y se borra al volver a Pendiente; `registrarCompra`/`quitarCompra`) y venta (por defecto kilos totales con las plateadas mezcladas, al costo promedio de todo; con el interruptor "Vendí las plateadas aparte" se cargan kilos y precio de plateadas por separado y cada parte usa su costo). `calcCaja()` da plata que tenés, ganancia de lo vendido (costo promedio del kilo comprado) y kilos sin vender. Todos los movimientos se pueden editar (`editarMov`, monto, kilos y nota) y borrar. Los movimientos van por la misma `cola` con `tabla: "movimientos"`; si falta la tabla (`cajaOK` false) quedan en el aparato y se suben cuando exista.
- Link para vendedores: botón "Compartir link para vendedores" arriba en Cargar (`abrirLink`, `#linkDlg`). El link es `form.html?c=` + JSON en base64 con `d` (día fijo o vacío), `f` (horarios de `cfg.franjas`, default `FRANJAS`) y `p` (lo que pagás por moneda). El formulario muestra cuánto se les paga e inserta el vendedor con `monedas._precios` (precio prometido) y `monedas._link` (franja y fecha de envío). En la app: etiqueta "Nuevo · del link" (48 h), aviso al llegar y se ubica solo en el mapa (`avisarLinks`). `cuando(v)` muestra la franja del link.
- Configuración: primero un menú (`cfgMenu`) y al tocar una opción se ve solo esa sección (`cfgVer(sec)`, secciones con `data-sec`).
- Editar vendedor: botón "Editar" (lápiz) en cada tarjeta y en la próxima parada, o tocando el nombre. `editar(id)` carga los datos en la pestaña Cargar (`editId`); si cambia la dirección se vuelve a ubicar en el mapa.
- WhatsApp: `cfg.wspAbre` "link" (por defecto) hace que los botones de `#wspDlg` sean links wa.me que se tocan con el dedo: así el iPhone abre el WhatsApp común aunque esté WhatsApp Business. "app" usa whatsapp:// (abre el que prefiera el iPhone, puede ser Business). Un mensaje predeterminado en `cfg.mensaje` (original en `MENSAJE`, acepta {nombre} {total} {direccion} {cuando}). Al tocar WhatsApp, `#wspDlg` deja mandar ese o escribir otro.

## Al hacer cambios
- Subir `VERSION` en `index.html` (formato `AAAA-MM-DD-x`) para que los celulares se actualicen solos.
- Si se agregan archivos que la app necesita sin internet, sumarlos a `PRE_APP` en `sw.js` y subir el nombre de la caché `APP`.
