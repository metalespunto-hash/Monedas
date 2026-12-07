// Función "avisar" (Supabase Edge Function).
// GET  → devuelve la llave pública para que la app se anote a los avisos (la crea la primera vez).
// POST → la llama la base de datos cuando entra un vendedor del link: manda el aviso a los aparatos anotados.
// Crearla con "Verify JWT" apagado: la llaman la base de datos y la app sin usuario.
import { createClient } from "npm:@supabase/supabase-js@2.45.4";
import webpush from "npm:web-push@3.6.7";

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
const cors = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "*", "Content-Type": "application/json" };

async function llaves() {
  const r = await db.from("ajustes").select("valor").eq("clave", "vapid").maybeSingle();
  if (r.data) return JSON.parse(r.data.valor);
  const k = webpush.generateVAPIDKeys();
  await db.from("ajustes").upsert({ clave: "vapid", valor: JSON.stringify(k) });
  return k;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    const k = await llaves();
    if (req.method === "GET") return new Response(JSON.stringify({ publicKey: k.publicKey }), { headers: cors });

    // Solo avisa de un vendedor del link recién anotado (así nadie puede mandar avisos falsos)
    const { id } = await req.json();
    const v = (await db.from("vendedores").select("nombre, apellido, localidad, monedas").eq("id", id).maybeSingle()).data;
    const link = v?.monedas?._link;
    if (!link || Date.now() - new Date(link.enviado).getTime() > 10 * 60 * 1000) return new Response("{}", { headers: cors });

    // Una sola vez por vendedor
    const ya = (await db.from("ajustes").select("valor").eq("clave", "ultimo_aviso").maybeSingle()).data;
    if (ya && ya.valor === String(id)) return new Response("{}", { headers: cors });
    await db.from("ajustes").upsert({ clave: "ultimo_aviso", valor: String(id) });

    const nombre = [v.nombre, v.apellido].filter(Boolean).join(" ") || "Alguien";
    const aviso = JSON.stringify({
      title: "Nuevo vendedor del link",
      body: `${nombre}${v.localidad ? " (" + v.localidad + ")" : ""} se anotó para venderte monedas${link.franja ? " · " + link.franja : ""}`,
    });
    webpush.setVapidDetails("https://metalespunto-hash.github.io/Monedas/", k.publicKey, k.privateKey);
    const subs = (await db.from("push_subs").select("endpoint, sub")).data || [];
    let enviados = 0;
    await Promise.all(subs.map(async (s) => {
      try { await webpush.sendNotification(s.sub, aviso, { TTL: 86400, urgency: "high" }); enviados++; }
      catch (e) { if (e?.statusCode === 404 || e?.statusCode === 410) await db.from("push_subs").delete().eq("endpoint", s.endpoint); }
    }));
    return new Response(JSON.stringify({ enviados }), { headers: cors });
  } catch (e) {
    return new Response(JSON.stringify({ error: String(e) }), { status: 500, headers: cors });
  }
});
