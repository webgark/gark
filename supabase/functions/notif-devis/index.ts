// ============================================================
//  GARK — Alerte quand une nouvelle demande arrive
//  Supabase Edge Function « notif-devis », appelée par un
//  Database Webhook (INSERT sur devis et contacts).
//
//  AUCUNE clé dans ce fichier : tout est dans
//  Supabase > Edge Functions > Secrets :
//    GARK_WEBHOOK_SECRET  mot de passe long inventé par vous (obligatoire)
//    -- WhatsApp (CallMeBot, gratuit) --
//    CALLMEBOT_PHONE      votre numéro, ex : 212612345678
//    CALLMEBOT_APIKEY     clé reçue de CallMeBot sur WhatsApp
//    -- Email (Resend) --
//    RESEND_API_KEY       clé API Resend
//    NOTIF_EMAIL          adresse qui reçoit l'alerte
//    NOTIF_FROM           (facultatif) expéditeur, défaut onboarding@resend.dev
//    SITE_URL             (facultatif) ex : https://webgark.github.io/gark
//  Seuls les canaux configurés sont utilisés.
// ============================================================

const env = (k: string) => (Deno.env.get(k) || "").trim();

function line(label: string, v: unknown) {
  const s = String(v ?? "").trim();
  return s ? `${label} : ${s}` : "";
}

function buildMessage(table: string, r: Record<string, unknown>) {
  const nom = [r.prenom, r.nom].filter(Boolean).join(" ") || "Sans nom";
  const site = env("SITE_URL") || "https://webgark.github.io/gark";
  if (table === "contacts") {
    const text = [
      "📩 Nouveau message GARK",
      line("Nom", nom),
      line("Téléphone", r.telephone),
      line("Email", r.email),
      line("Sujet", r.sujet),
      line("Message", String(r.message ?? "").slice(0, 300)),
      `${site}/admin-contact.html`,
    ].filter(Boolean).join("\n");
    return { subject: `Nouveau message : ${nom}`, text };
  }
  const est = r.estimation_min != null
    ? `${Math.round(Number(r.estimation_min))} – ${Math.round(Number(r.estimation_max))} DH`
    : "";
  const text = [
    "🔔 Nouvelle demande de devis GARK",
    line("Nom", nom),
    line("Téléphone", r.telephone),
    line("Ville", r.commune),
    line("Service", r.projet),
    line("Nombre", r.surface),
    line("Estimation", est),
    line("Connu par", r.connu_par || r.origine),
    line("Message", String(r.message ?? "").slice(0, 300)),
    `${site}/admin-devis.html?open=${r.id}`,
  ].filter(Boolean).join("\n");
  return { subject: `Nouvelle demande de devis : ${nom}`, text };
}

async function sendWhatsApp(text: string) {
  const phone = env("CALLMEBOT_PHONE"), key = env("CALLMEBOT_APIKEY");
  if (!phone || !key) return "whatsapp: non configuré";
  const url = "https://api.callmebot.com/whatsapp.php?phone=" + encodeURIComponent(phone) +
    "&text=" + encodeURIComponent(text) + "&apikey=" + encodeURIComponent(key);
  const res = await fetch(url);
  return `whatsapp: ${res.status}`;
}

async function sendEmail(subject: string, text: string) {
  const key = env("RESEND_API_KEY"), to = env("NOTIF_EMAIL");
  if (!key || !to) return "email: non configuré";
  const res = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: { Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
    body: JSON.stringify({ from: env("NOTIF_FROM") || "GARK <onboarding@resend.dev>", to: [to], subject, text }),
  });
  return `email: ${res.status}`;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });
  const secret = env("GARK_WEBHOOK_SECRET");
  if (!secret || req.headers.get("x-gark-secret") !== secret) {
    return new Response("Unauthorized", { status: 401 });
  }
  let body: { type?: string; table?: string; record?: Record<string, unknown> };
  try { body = await req.json(); } catch { return new Response("Bad request", { status: 400 }); }
  if (body.type !== "INSERT" || !body.record || !["devis", "contacts"].includes(body.table || "")) {
    return new Response("ignored", { status: 200 });
  }
  // Les devis créés par l'admin lui-même (devis sur place) ne déclenchent pas d'alerte
  if (body.table === "devis" && body.record.source === "terrain") return new Response("ignored", { status: 200 });

  const { subject, text } = buildMessage(body.table!, body.record);
  const results = await Promise.allSettled([sendWhatsApp(text), sendEmail(subject, text)]);
  const out = results.map((r) => r.status === "fulfilled" ? r.value : "erreur: " + String(r.reason));
  console.log(out.join(" | "));
  return new Response(JSON.stringify(out), { headers: { "Content-Type": "application/json" } });
});
