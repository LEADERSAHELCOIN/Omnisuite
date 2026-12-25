const SUPABASE_URL = "https://cgfsjylximcvozeqigtl.supabase.co";
const SUPABASE_ANON_KEY = "sb_publishable_EeVIXqXsGgOq5owy_01EgQ_ICLMxj59";
const supabaseClient = window.supabase
  ? window.supabase.createClient(SUPABASE_URL, SUPABASE_ANON_KEY)
  : null;

async function syncFromSupabase() {
  if (!supabaseClient) return;
  const { data: rows, error } = await supabaseClient
    .from("companies")
    .select("company_code, slug");
  if (error) {
    console.warn("Supabase:", error.message);
    return;
  }
  console.log("Supabase connecté, compagnies trouvées :", rows.length)

const STORAGE_KEY = "omnisuite-demo-v1";
const companySeed = [
  { id: "OMN-1042", slug: "sahel-express", name: "Sahel Express", city: "Bamako", rating: "4,8", initials: "SE", color: "mint", routes: ["Bamako — Dakar", "Bamako — Ségou", "Bamako — Ouagadougou"], price: 18000, phone: "+223 70 12 34 56", buses: 24 },
  { id: "OMN-1043", slug: "lagune-voyages", name: "Lagune Voyages", city: "Abidjan", rating: "4,6", initials: "LV", color: "amber", routes: ["Abidjan — Bouaké", "Abidjan — Bamako", "Abidjan — Lomé"], price: 14500, phone: "+225 07 08 09 10", buses: 42 }
];
const employees = [
  { name: "Aïssata Traoré", role: "Chef d'agence", location: "Bamako, Sogoniko", status: "En service", initials: "AT", color: "peach", time: "depuis 07:42" },
  { name: "Moussa Koné", role: "Chauffeur · SE 208", location: "Route de Ségou", status: "En service", initials: "MK", color: "blue", time: "depuis 06:18" },
  { name: "Mamadou Diallo", role: "Dispatcheur", location: "Dépôt central", status: "Pause", initials: "MD", color: "purple", time: "depuis 12:05" },
  { name: "Fatoumata Coulibaly", role: "Chauffeur · SE 114", location: "Hors ligne · 8 min", status: "Hors service", initials: "FC", color: "pink", time: "hier à 19:20" }
];
const fmt = (n) => new Intl.NumberFormat("fr-FR").format(n);
const money = (fcfa, usd = false) => usd ? `$${(fcfa / 610).toFixed(2)}` : `${fmt(fcfa)} FCFA`;
const initialState = {
  view: "portal", role: "admin_societe", company: "sahel-express", currency: "FCFA", companies: [],
  messages: [
    { author: "Aïssata Traoré", initials: "AT", time: "08:42", text: "Bonjour l'équipe 👋 Les départs de 9h sont tous confirmés." },
    { author: "Moussa Koné", initials: "MK", time: "08:51", text: "Bien reçu. Le car SE 208 a quitté Sogoniko, direction Ségou." },
    { author: "Vous", initials: "AD", time: "09:03", text: "Merci Moussa. Bonne route à tous !" }
  ],
  reports: [{ title: "Contrôle routier", place: "Kati · RN1", time: "Il y a 18 min", kind: "warning" }],
  statusOverrides: {}, statusTimes: {}, pinned: false, trialEnds: Date.now() + 6 * 24 * 60 * 60 * 1000
};
let state = { ...initialState, ...(readSaved() || {}) };
let activeTab = "general";
let modalData = null;
let search = { from: "", to: "", date: "", query: "" };

function readSaved() {
  try { return JSON.parse(localStorage.getItem(STORAGE_KEY)); } catch { return null; }
}
function save() {
  try { localStorage.setItem(STORAGE_KEY, JSON.stringify(state)); } catch { toast("La sauvegarde locale est indisponible."); }
}
function escapeHTML(value = "") {
  return String(value).replace(/[&<>"']/g, (char) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[char]));
}
function allCompanies() { return [...companySeed, ...(state.companies || [])]; }
function company() { return allCompanies().find((item) => item.slug === state.company) || companySeed[0]; }
function companyLogo(item, className = "company-logo") {
  return item.logo
    ? `<img class="${className} uploaded-logo" src="${escapeHTML(item.logo)}" alt="Logo ${escapeHTML(item.name)}">`
    : `<span class="${className} ${item.color || "mint"}">${escapeHTML(item.initials)}</span>`;
}
function readImageAsDataUrl(file) {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => typeof reader.result === "string" ? resolve(reader.result) : reject(new Error("Image illisible."));
    reader.onerror = () => reject(new Error("Impossible de lire ce fichier image."));
    reader.readAsDataURL(file);
  });
}
function roleTitle() {
  return ({ admin_societe: "Administrateur", chef_agence: "Chef d'agence", chauffeur_convoyeur: "Chauffeur-convoyeur", dispatcheur: "Dispatcheur" })[state.role];
}
function currentEmployees() {
  return employees.map((person, i) => ({
    ...person,
    status: state.statusOverrides[i] || person.status,
    time: state.statusTimes[i] || person.time
  }));
}
function navItems() {
  const all = {
    admin_societe: [["dashboard", "Vue d'ensemble", "◫"], ["team", "Équipe & présences", "♧"], ["fleet", "Flotte & lignes", "▤"], ["billing", "Caisse & abonnement", "◈"], ["payments", "Moyens de paiement", "⌘"], ["discussion", "Discussion", "◌"]],
    chef_agence: [["counter", "Guichet billetterie", "▣"], ["packages", "Colis", "▧"], ["billing", "Ma caisse du jour", "◈"], ["discussion", "Discussion", "◌"]],
    chauffeur_convoyeur: [["trip", "Mon trajet", "⌁"], ["scan", "Scanner un billet", "▣"], ["packages", "Livraisons & colis", "▧"], ["expenses", "Dépenses carburant", "◈"], ["discussion", "Discussion", "◌"]],
    dispatcheur: [["dispatch", "Ordres de mission", "⌁"], ["returns", "Retour à vide", "↗"], ["discussion", "Discussion", "◌"]]
  };
  return all[state.role];
}
function shell(content) {
  const isPortal = state.view === "portal";
  return `${isPortal ? "" : `<aside class="sidebar" id="sidebar">
      <a class="brand" href="#" data-view="dashboard"><span class="brand-mark">O</span><span>omni<span class="brand-light">suite</span></span></a>
      <button class="company-switch">${companyLogo(company(), "company-logo small-logo")}<span class="switch-copy"><b>${escapeHTML(company().name)}</b><small>${escapeHTML(company().id)} · Essai gratuit</small></span><span class="chevron">⌄</span></button>
      <div class="sidebar-label">ESPACE SOCIÉTÉ</div>
      <nav class="side-nav">${navItems().map(([id, label, icon]) => `<button class="nav-link ${state.view === id ? "active" : ""}" data-view="${id}"><span class="nav-icon">${icon}</span>${label}${id === "discussion" ? '<span class="nav-dot"></span>' : ""}</button>`).join("")}</nav>
      <div class="sidebar-bottom">
        <div class="trial-mini"><span class="trial-spark">✳</span><div><b>Essai gratuit</b><small>Encore 6 jours</small></div><span class="trial-arrow">→</span></div>
        <button class="profile-button" data-action="profile"><span class="avatar avatar-dark">AD</span><span><b>Amadou Dembélé</b><small>${roleTitle()}</small></span><span class="more">···</span></button>
      </div>
    </aside>`}
    <main class="${isPortal ? "public-main" : "workspace"}">
      ${isPortal ? "" : `<header class="topbar"><button class="mobile-menu" data-action="menu">☰</button><div class="crumb"><span>Espace société</span><b>/</b><strong>${pageTitle()}</strong></div><div class="top-actions"><span class="connection"><i></i> Tout est à jour</span><button class="icon-button" aria-label="Notifications">♧<span class="notification-dot"></span></button><button class="avatar avatar-small">AD</button></div></header>`}
      ${content}
    </main>
    <div class="toast-container" id="toasts"></div>`;
}
function pageTitle() {
  return ({ dashboard: "Vue d'ensemble", team: "Équipe & présences", fleet: "Flotte & lignes", billing: "Caisse & abonnement", payments: "Moyens de paiement", discussion: "Discussion", counter: "Guichet billetterie", packages: "Colis & livraisons", trip: "Mon trajet", scan: "Scanner un billet", expenses: "Dépenses carburant", dispatch: "Ordres de mission", returns: "Retour à vide" })[state.view] || "Omnisuite";
}
function portal() {
  const companies = allCompanies().filter((item) => {
    const text = `${item.name} ${item.routes.join(" ")} ${item.city}`.toLowerCase();
    return (!search.query || text.includes(search.query.toLowerCase())) &&
      (!search.from || item.routes.some((route) => route.toLowerCase().includes(search.from.toLowerCase()))) &&
      (!search.to || item.routes.some((route) => route.toLowerCase().includes(search.to.toLowerCase())));
  });
  return `<div class="public-nav"><a class="brand" href="#" data-view="portal"><span class="brand-mark">O</span><span>omni<span class="brand-light">suite</span></span></a>
      <div class="public-links"><a href="#companies">Voyager</a><a href="#how">Comment ça marche</a><button class="text-button" data-action="login">Se connecter</button><button class="button button-dark" data-action="company">Ajouter ma compagnie <span>↗</span></button></div></div>
    <section class="hero">
      <div class="hero-copy"><div class="eyebrow"><span class="eyebrow-line"></span> LE VOYAGE, AUTREMENT</div><h1>Chaque route<br>vous <span>rapproche.</span></h1>
      <p>Réservez vos trajets, suivez vos colis et voyagez l'esprit tranquille. Tout le transport régional, au même endroit.</p>
      <div class="hero-trust"><div class="trust-avatars"><span>AT</span><span>MK</span><span>FD</span><i>+</i></div><span><b>12 000+</b> voyageurs nous font confiance</span></div></div>
      <div class="hero-art" aria-label="Illustration d'un car de voyage"><div class="sun"></div><div class="hill hill-back"></div><div class="hill hill-front"></div><div class="road"></div><div class="bus-art"><div class="bus-window"><i></i><i></i><i></i><i></i></div><div class="bus-sign">SAHEL EXPRESS</div><div class="bus-wheel wheel-one"></div><div class="bus-wheel wheel-two"></div></div><div class="route-tag tag-top"><span class="tag-pin">⌖</span><span><small>EN ROUTE VERS</small><b>Dakar, Sénégal</b></span></div><div class="route-tag tag-bottom"><span class="tag-check">✓</span><span><small>PROCHAIN DÉPART</small><b>Aujourd'hui · 14:30</b></span></div><div class="art-caption">Bamako <span>——— ◉ ———</span> Dakar</div></div>
    </section>
    <section class="search-wrap"><div class="search-card">
      <label class="search-field"><span class="field-icon">⌖</span><span><small>VILLE DE DÉPART</small><input id="from-search" placeholder="D'où partez-vous ?" value="${escapeHTML(search.from)}"></span></label>
      <button class="swap-button" data-action="swap" aria-label="Inverser le trajet">⇄</button>
      <label class="search-field"><span class="field-icon">◎</span><span><small>VILLE D'ARRIVÉE</small><input id="to-search" placeholder="Où allez-vous ?" value="${escapeHTML(search.to)}"></span></label>
      <label class="search-field date-field"><span class="field-icon">▦</span><span><small>DATE DE VOYAGE</small><input type="date" id="date-search" value="${escapeHTML(search.date)}"></span></label>
      <button class="button button-lime search-button" data-action="search">Rechercher <span>↗</span></button>
    </div><div class="search-hint"><span>✦</span> Plus de 40 destinations à découvrir</div></section>
    <section class="companies-section" id="companies"><div class="section-heading"><div><div class="eyebrow"><span class="eyebrow-line"></span> NOS COMPAGNIES</div><h2>Choisissez votre <span>compagnie.</span></h2></div><button class="inline-link" data-action="show-all">Toutes les compagnies <span>↗</span></button></div>
      <div class="company-grid">${companies.length ? companies.map(companyCard).join("") : `<div class="empty-state">Aucune compagnie ne dessert ce trajet. Essayez une autre ville.</div>`}</div></section>
    <section class="partner-banner"><div class="partner-icon">↗</div><div><span>VOUS ÊTES TRANSPORTEUR ?</span><h3>Faites grandir votre compagnie.</h3><p>Billetterie, flotte et équipe réunies dans un seul outil.</p></div><button class="button button-lime" data-action="company">Ajouter ma compagnie <span>↗</span></button><div class="partner-note">7 jours offerts · Sans engagement</div></section>
    <footer class="public-footer"><a class="brand" href="#" data-view="portal"><span class="brand-mark">O</span><span>omni<span class="brand-light">suite</span></span></a><span>Le transport régional, connecté.</span><span>© 2025 Omnisuite</span></footer>`;
}
function companyCard(item) {
  const routes = item.routes || [];
  return `<article class="company-card"><div class="card-company-top">${companyLogo(item)}<div class="company-identity"><b>${escapeHTML(item.name)}</b><span>● Vérifiée <i>·</i> ${escapeHTML(item.city || "Compagnie")}</span></div><span class="rating">★ ${item.rating || "Nouveau"}</span></div>
    <div class="route-chips">${routes.length ? routes.slice(0, 2).map((route) => `<span>${escapeHTML(route)}</span>`).join("") : "<span>Lignes à configurer</span>"}${routes.length > 2 ? `<span class="chip-more">+${routes.length - 2} lignes</span>` : ""}</div>
    <div class="card-company-bottom"><div><small>À PARTIR DE</small><b>${item.price ? money(item.price) : "Tarifs à venir"} ${item.price ? "<em>/ pers.</em>" : ""}</b></div><button class="button button-outline" data-action="book" data-company="${escapeHTML(item.slug)}">Choisir un trajet <span>↗</span></button></div></article>`;
}
function dashboard() {
  const emp = currentEmployees();
  return `<div class="page-content"><div class="welcome-row"><div><div class="eyebrow"><span class="eyebrow-line"></span> MARDI 24 JUIN 2025</div><h1>Bonjour Amadou <span class="wave">✳</span></h1><p>Voici ce qui se passe chez ${escapeHTML(company().name)} aujourd'hui.</p></div><button class="button button-dark" data-action="new-trip">＋ Nouveau départ</button></div>
    <div class="metric-grid"><article class="metric-card"><div class="metric-top"><span>Voyageurs aujourd'hui</span><span class="metric-icon lime-icon">♙</span></div><b>248</b><div class="metric-foot"><span class="positive">↗ 12,8%</span> <span>vs. hier</span><div class="sparkline green-spark">▂▃▂▅▃▆▄▇▅█▆</div></div></article>
    <article class="metric-card"><div class="metric-top"><span>Recettes du jour</span><span class="metric-icon orange-icon">◈</span></div><b>${money(2845000)}</b><div class="metric-foot"><span class="positive">↗ 8,2%</span> <span>vs. hier</span><div class="sparkline orange-spark">▂▂▄▃▅▄▃▆▅▇█</div></div></article>
    <article class="metric-card"><div class="metric-top"><span>Trajets en cours</span><span class="metric-icon blue-icon">⌁</span></div><b>12 <small class="metric-unit">/ 18</small></b><div class="metric-foot"><span class="neutral">6 départs à venir</span><div class="progress-track"><i style="width:66%"></i></div></div></article>
    <article class="metric-card"><div class="metric-top"><span>Flotte disponible</span><span class="metric-icon purple-icon">▤</span></div><b>21 <small class="metric-unit">/ 24 cars</small></b><div class="metric-foot"><span class="positive">87,5% opérationnels</span><div class="progress-track"><i style="width:87%"></i></div></div></article></div>
    <div class="dashboard-grid"><section class="panel map-panel"><div class="panel-heading"><div><h2>Carte en direct</h2><p>Suivi de votre flotte sur la route</p></div><button class="icon-button pale-icon" aria-label="Options">···</button></div><div class="live-map"><div class="map-grid"></div><div class="map-river"></div><div class="map-road road-a"></div><div class="map-road road-b"></div><div class="map-road road-c"></div><div class="map-label label-bamako">Bamako <i>◎</i></div><div class="map-label label-segou">Ségou</div><div class="map-label label-kayes">Kayes</div><div class="map-label label-kati">Kati</div><div class="map-pin pin-one"><span>SE 208</span>●</div><div class="map-pin pin-two"><span>SE 114</span>●</div><div class="map-pin pin-three"><span>SE 301</span>●</div><div class="map-zoom"><button>＋</button><button>−</button></div><div class="map-legend"><span><i class="legend-green"></i> En route</span><span><i class="legend-orange"></i> Arrêt</span><span><i class="legend-gray"></i> Hors ligne</span></div><div class="map-provider">Données de démonstration · OpenStreetMap</div></div></section>
    <section class="panel departures-panel"><div class="panel-heading"><div><h2>Prochains départs</h2><p>Les voyages à venir aujourd'hui</p></div><button class="inline-link" data-view="fleet">Tout voir <span>↗</span></button></div><div class="departure-list">${[
      ["14:30", "Bamako → Dakar", "SE 208 · 45 places", "En embarquement", "orange"],
      ["15:00", "Bamako → Ségou", "SE 114 · 32 places", "À l'heure", "green"],
      ["16:15", "Bamako → Ouagadougou", "SE 301 · 40 places", "À l'heure", "green"]
    ].map((trip) => `<div class="departure-row"><b class="departure-time">${trip[0]}</b><span class="departure-route"><b>${trip[1]}</b><small>${trip[2]}</small></span><span class="status-pill ${trip[4]}"><i></i>${trip[3]}</span></div>`).join("")}</div><button class="panel-footer-link" data-view="fleet">Voir tous les départs <span>→</span></button></section>
    <section class="panel team-panel"><div class="panel-heading"><div><h2>Équipe en service</h2><p>Statut de vos collaborateurs</p></div><button class="inline-link" data-view="team">Voir l'équipe <span>↗</span></button></div><div class="team-list">${emp.slice(0, 3).map((person) => `<div class="team-row"><span class="avatar ${person.color}">${person.initials}</span><span class="person-detail"><b>${person.name}</b><small>${person.role} · ${person.location}</small></span><span class="live-status ${person.status === "En service" ? "on" : person.status === "Pause" ? "pause" : "off"}"><i></i>${person.status}</span></div>`).join("")}</div></section>
    <section class="panel alert-panel"><div class="panel-heading"><div><h2>Signalements récents</h2><p>Remontées de votre équipe</p></div><span class="alert-count">${state.reports.length}</span></div>${state.reports.slice(0, 2).map((report) => `<div class="alert-row"><span class="alert-symbol ${report.kind}">${report.kind === "critical" ? "!" : "⚑"}</span><span><b>${escapeHTML(report.title)}</b><small>${escapeHTML(report.place)} · ${escapeHTML(report.time)}</small></span><button class="more">···</button></div>`).join("")}<button class="panel-footer-link" data-view="discussion">Ouvrir les signalements <span>→</span></button></section></div>
    <div class="demo-strip"><span>✦</span> Données de démonstration <span class="strip-divider">·</span> L'espace est prérempli pour vous faire découvrir Omnisuite. <button data-action="simulate-trial">Simuler fin d'essai <span>→</span></button></div></div>`;
}
function team() {
  return `<div class="page-content"><div class="welcome-row compact"><div><div class="eyebrow"><span class="eyebrow-line"></span> VOTRE ÉQUIPE</div><h1>Équipe & présences</h1><p>Suivez les statuts de vos collaborateurs en temps réel.</p></div><button class="button button-dark" data-action="invite">＋ Inviter un employé</button></div>
    <div class="invite-banner"><div class="invite-icon">↗</div><div><b>Votre lien d'inscription est prêt</b><p>Partagez-le pour que vos employés rejoignent votre espace.</p></div><code>sahel-express.omnisuite.app/inscription</code><button class="button button-outline" data-action="copy-link">Copier le lien</button></div>
    <div class="filter-row"><div class="tab-pills"><button class="selected">Tous <span>12</span></button><button>En service <span>8</span></button><button>Pause <span>2</span></button><button>Hors service <span>2</span></button></div><button class="filter-button">⌕ Rechercher un employé</button></div>
    <section class="panel table-panel"><div class="table-wrap"><table><thead><tr><th>COLLABORATEUR</th><th>RÔLE</th><th>AGENCE / POSITION</th><th>STATUT EN DIRECT</th><th>DERNIÈRE ACTIVITÉ</th><th></th></tr></thead><tbody>${currentEmployees().map((person, i) => `<tr><td><span class="table-person"><span class="avatar ${person.color}">${person.initials}</span><b>${person.name}</b></span></td><td>${person.role}</td><td>${person.location}</td><td><select class="status-select ${person.status === "En service" ? "status-on" : person.status === "Pause" ? "status-pause" : "status-off"}" data-status="${i}">${["En service", "Pause", "Fin de service", "Hors service"].map((item) => `<option ${person.status === item ? "selected" : ""}>${item}</option>`).join("")}</select></td><td class="muted-text">${person.time}</td><td><button class="more">···</button></td></tr>`).join("")}</tbody></table></div><div class="table-note">4 collaborateurs affichés sur 12 <span>·</span> Comptes employés illimités</div></section></div>`;
}
function fleet() {
  const vehicles = [["SE 208", "Yutong ZK6122 · 45 places", "En route", "Bamako → Dakar", "green"], ["SE 114", "Volvo B9R · 32 places", "À l'agence", "Gare de Sogoniko", "blue"], ["SE 301", "Scania Irizar · 40 places", "En route", "Bamako → Ouagadougou", "green"], ["SE 090", "Mercedes Sprinter · 18 places", "Maintenance", "Atelier central", "orange"], ["SE 022", "Yutong ZK6122 · 45 places", "En route", "Bamako → Kayes", "green"], ["SE 177", "Volvo B9R · 32 places", "À l'agence", "Gare de Sogoniko", "blue"]];
  return `<div class="page-content"><div class="welcome-row compact"><div><div class="eyebrow"><span class="eyebrow-line"></span> OPÉRATIONS</div><h1>Flotte & lignes</h1><p>Gérez vos véhicules, itinéraires et départs.</p></div><button class="button button-dark" data-action="new-trip">＋ Ajouter un véhicule</button></div><div class="fleet-stats"><div><span>Véhicules</span><b>24</b></div><div><span>En service</span><b class="green-text">18</b></div><div><span>En maintenance</span><b class="orange-text">3</b></div><div><span>Lignes actives</span><b>14</b></div></div><section class="panel table-panel"><div class="panel-heading fleet-heading"><div><h2>Votre flotte</h2><p>6 véhicules récemment actifs</p></div><button class="filter-button">Tous les véhicules ⌄</button></div><div class="table-wrap"><table><thead><tr><th>VÉHICULE</th><th>MODÈLE</th><th>STATUT</th><th>POSITION / PROCHAIN TRAJET</th><th></th></tr></thead><tbody>${vehicles.map((v) => `<tr><td><b>${v[0]}</b></td><td>${v[1]}</td><td><span class="status-pill ${v[4]}"><i></i>${v[2]}</span></td><td>${v[3]}</td><td><button class="more">···</button></td></tr>`).join("")}</tbody></table></div></section><div class="zone-grid"><div class="zone-card"><span>◎</span><div><small>ZONE GÉOGRAPHIQUE</small><b>District de Bamako</b><p>4 lignes · 9 véhicules</p></div></div><div class="zone-card"><span>⌖</span><div><small>ZONE GÉOGRAPHIQUE</small><b>Centre & Ségou</b><p>3 lignes · 5 véhicules</p></div></div><div class="zone-card"><span>⌖</span><div><small>ZONE GÉOGRAPHIQUE</small><b>Kayes & l'Ouest</b><p>4 lignes · 6 véhicules</p></div></div><div class="zone-card"><span>⌖</span><div><small>ZONE GÉOGRAPHIQUE</small><b>Corridor international</b><p>3 lignes · 4 véhicules</p></div></div></div></div>`;
}
function discussion() {
  const content = activeTab === "general" ? `<div class="chat-layout"><div class="chat-main"><div class="pinned-note"><span>⌑</span><div><b>${state.pinned ? "Message épinglé par l'administrateur" : "Note de l'administrateur"}</b><p>Merci de confirmer les départs dans le groupe avant 8h. Bonne route à tous !</p></div><button data-action="pin">⌑</button></div><div class="chat-messages">${state.messages.map((message, i) => `<div class="chat-message"><span class="avatar ${i % 2 ? "blue" : "peach"}">${escapeHTML(message.initials)}</span><div><div class="message-meta"><b>${escapeHTML(message.author)}</b><time>${escapeHTML(message.time)}</time></div><p>${escapeHTML(message.text)}</p></div></div>`).join("")}</div><form class="chat-input" id="chat-form"><button type="button" class="attach-button" data-action="attach">＋</button><input name="message" placeholder="Écrire un message à l'équipe…" autocomplete="off" required><span class="offline-label">↯ Hors ligne pris en charge</span><button class="send-button" aria-label="Envoyer">↑</button></form></div><aside class="chat-aside"><div class="aside-card"><div class="aside-card-title"><b>En ligne maintenant</b><span class="online-count">8</span></div>${currentEmployees().slice(0, 3).map((p) => `<div class="online-person"><span class="avatar avatar-tiny ${p.color}">${p.initials}</span><span>${p.name}</span><i class="online-indicator"></i></div>`).join("")}<button class="aside-link" data-view="team">Voir les 12 membres →</button></div><div class="aside-card"><div class="aside-card-title"><b>À venir</b></div><div class="meeting-mini"><span class="meeting-date"><b>26</b><small>JUIN</small></span><span><b>Point hebdomadaire</b><small>Jeudi · 10:00 · Salle équipe</small></span></div><button class="aside-link" data-action="new-meeting">＋ Créer une réunion</button></div></aside></div>` :
  activeTab === "reports" ? `<div class="discussion-columns"><div class="panel report-form"><div class="panel-heading"><div><h2>Nouveau signalement</h2><p>Partagez rapidement un incident avec votre équipe.</p></div></div><form id="report-form"><label>Catégorie<select name="category"><option>Route / Piste</option><option>Panne</option><option>Retard / Contrôle</option><option>Colis</option></select></label><label>Que se passe-t-il ?<textarea name="details" placeholder="Décrivez brièvement la situation…" required></textarea></label><div class="report-attach-row"><button type="button" class="button button-outline" data-action="attach">＋ Ajouter une photo</button><button type="button" class="button button-outline" data-action="location">⌖ Joindre ma position</button></div><button class="button button-dark full-button">Envoyer le signalement <span>↗</span></button></form></div><div><div class="section-overline">ACTIVITÉ RÉCENTE</div>${state.reports.map((r) => `<div class="report-card"><span class="alert-symbol ${r.kind}">⚑</span><div><b>${escapeHTML(r.title)}</b><p>${escapeHTML(r.place)} · ${escapeHTML(r.time)}</p><span class="status-pill ${r.kind === "critical" ? "red" : "orange"}"><i></i>${r.kind === "critical" ? "Critique" : "À suivre"}</span></div></div>`).join("")}</div></div>` :
  `<div class="meeting-layout"><div><div class="section-overline">PROCHAIN RENDEZ-VOUS</div><div class="meeting-card"><span class="meeting-date big-date"><b>26</b><small>JUIN</small></span><div><span class="status-pill green"><i></i>Confirmée</span><h2>Point hebdomadaire</h2><p>Jeudi 26 juin · 10:00 – 10:45</p><p class="muted-text">Salle équipe · En ligne</p><div class="attendees"><span class="avatar avatar-tiny peach">AT</span><span class="avatar avatar-tiny blue">MK</span><span class="avatar avatar-tiny purple">MD</span><span class="avatar avatar-tiny">+5</span><small>8 participants</small></div><button class="button button-outline" data-action="attend">✓ Je participe</button></div></div><div class="section-overline upcoming-label">À VENIR</div><div class="meeting-row"><span class="meeting-date"><b>28</b><small>JUIN</small></span><span><b>Sécurité & itinéraires</b><small>Samedi · 14:00 · Salle équipe</small></span><button class="button button-outline" data-action="attend">Je participe</button></div></div><aside class="meeting-create"><div class="meeting-illustration">◷</div><h3>Un point à organiser ?</h3><p>Rassemblez votre équipe pour préparer les prochains départs.</p><button class="button button-dark" data-action="new-meeting">＋ Créer une réunion</button><small>Admins et chefs d'agence peuvent créer une réunion.</small></aside></div>`;
  return `<div class="page-content"><div class="welcome-row compact"><div><div class="eyebrow"><span class="eyebrow-line"></span> VOTRE ÉQUIPE, CONNECTÉE</div><h1>Discussion</h1><p>Échangez, signalez et organisez-vous — au même endroit.</p></div></div><div class="discussion-tabs"><button class="${activeTab === "general" ? "active" : ""}" data-tab="general">Général <span>${state.messages.length}</span></button><button class="${activeTab === "reports" ? "active" : ""}" data-tab="reports">Signalements <span>${state.reports.length}</span></button><button class="${activeTab === "meetings" ? "active" : ""}" data-tab="meetings">Réunions</button><span class="private-badge">⌑ Privé · ${escapeHTML(company().name)}</span></div>${content}</div>`;
}
function payments() {
  const countryMethods = {
    "Mali": ["Orange Money", "Moov Money", "Carte bancaire", "Espèces au guichet"],
    "Sénégal": ["Wave", "Orange Money", "Carte bancaire", "Espèces au guichet"],
    "Côte d'Ivoire": ["Orange Money", "MTN MoMo", "Wave", "Carte bancaire", "Espèces au guichet"],
    "Burkina Faso": ["Orange Money", "Moov Money", "Carte bancaire", "Espèces au guichet"],
    "Niger": ["Orange Money", "Moov Money", "Carte bancaire", "Espèces au guichet"],
    "Guinée": ["Orange Money", "MTN MoMo", "Carte bancaire", "Espèces au guichet"],
    "Bénin": ["MTN MoMo", "Moov Money", "Carte bancaire", "Espèces au guichet"],
    "Togo": ["TMoney", "Moov Money", "Carte bancaire", "Espèces au guichet"],
    "International": ["Carte bancaire", "Espèces au guichet"]
  };
  const country = localStorage.getItem("omni-country") || "Mali";
  const methods = countryMethods[country] || countryMethods.Mali;
  return `<div class="page-content"><div class="welcome-row compact"><div><div class="eyebrow"><span class="eyebrow-line"></span> CONFIGURATION</div><h1>Moyens de paiement</h1><p>Choisissez les options de paiement proposées à vos voyageurs.</p></div><button class="button button-dark" data-action="save-payments">Enregistrer les modifications</button></div><div class="payment-country"><div><span class="country-icon">◎</span><span><b>Pays de votre compagnie</b><small>Les moyens disponibles s'adaptent à votre pays.</small></span></div><select id="country-select">${Object.keys(countryMethods).map((c) => `<option ${country === c ? "selected" : ""}>${c}</option>`).join("")}</select></div><div class="payment-grid">${methods.map((method, i) => `<article class="panel payment-method"><div class="method-heading"><span class="method-logo method-${i % 4}">${method.slice(0, 2).toUpperCase()}</span><label class="toggle"><input type="checkbox" ${["Espèces au guichet"].includes(method) ? "" : "checked"}><span></span></label></div><h3>${method}</h3><p>${method.includes("Carte") ? "Paiements sécurisés Visa & Mastercard." : method.includes("Espèces") ? "Paiement directement en agence." : `Recevez les paiements ${method} de vos clients.`}</p><label class="method-id">${method.includes("Carte") ? "IDENTIFIANT MARCHAND" : "NUMÉRO MARCHAND"}<input placeholder="${method.includes("Carte") ? "FedaPay / PayDunya" : "+223 70 00 00 00"}"></label></article>`).join("")}</div><div class="secure-note"><span>⌑</span><span><b>Vos paiements sont protégés.</b> Les paiements en ligne sont traités par des prestataires certifiés. Omnisuite ne stocke pas vos données bancaires.</span></div></div>`;
}
function billing() {
  return `<div class="page-content"><div class="welcome-row compact"><div><div class="eyebrow"><span class="eyebrow-line"></span> VOTRE COMPTE</div><h1>Caisse & abonnement</h1><p>Suivez vos recettes et choisissez la formule adaptée à votre flotte.</p></div><div class="currency-switch"><button class="${state.currency === "FCFA" ? "selected" : ""}" data-currency="FCFA">FCFA</button><button class="${state.currency === "USD" ? "selected" : ""}" data-currency="USD">$ USD</button></div></div><div class="trial-banner"><span class="trial-spark">✳</span><div><b>Votre essai gratuit est en cours</b><p>Profitez de tous les modules sans limite d'employés.</p></div><div class="trial-count"><b id="trial-count">6 jours</b><small>restants dans votre essai</small></div><button class="button button-dark" data-action="simulate-trial">Simuler fin d'essai</button></div><div class="plans-heading"><div><h2>Un tarif qui suit votre flotte.</h2><p>Tous les modules inclus · Employés illimités · Sans frais cachés</p></div><span class="billing-period">Facturation mensuelle</span></div><div class="plans-grid">${[
    ["01", "Par bus", "1 à 30 bus", "5 000", "8,20", "L'offre la plus flexible"],
    ["02", "Parc moyen", "31 à 60 bus", "240 000", "391", "Jusqu'à 60 bus"],
    ["03", "Grand parc", "61 à 100 bus", "475 000", "775", "Jusqu'à 100 bus"],
    ["04", "Illimité", "Plus de 100 bus", "1 000 000", "1 632", "Sans limite de flotte"]
  ].map((plan, i) => `<article class="plan-card ${i === 0 ? "plan-featured" : ""}"><span class="plan-number">PLAN ${plan[0]}</span><h3>${plan[1]}</h3><p>${plan[2]}</p>${i === 0 ? `<label class="bus-count-label">NOMBRE DE BUS <select id="bus-count">${Array.from({ length: 30 }, (_, j) => `<option value="${j + 1}" ${j === 23 ? "selected" : ""}>${j + 1} bus</option>`).join("")}</select></label>` : `<div class="plan-spacer"></div>`}<div class="plan-price"><b data-price="${i}" data-fcfa="${plan[3].replaceAll(" ", "")}" data-usd="${plan[4]}">${state.currency === "FCFA" ? plan[3] : plan[4]}</b><span>${state.currency === "FCFA" ? "FCFA" : "$"} / mois</span></div><small class="plan-desc">${i === 0 ? "calculé selon votre flotte" : plan[5]}</small><button class="button ${i === 0 ? "button-dark" : "button-outline"} full-button" data-action="subscribe" data-plan="${i}">Choisir ce plan <span>↗</span></button></article>`).join("")}</div><div class="commission-note"><b>Commissions transparentes</b><span>Guichet espèces : <strong>0 FCFA</strong></span><span>Billet payé en ligne : <strong>3 % · plafonné à 500 FCFA</strong></span><span>Bourse de retour à vide : <strong>5 %</strong></span></div></div>`;
}
function otherPage() {
  const details = {
    counter: ["Guichet billetterie QR", "Sélectionnez un trajet et émettez un billet en quelques secondes.", "Créer une réservation", "Prochains départs"],
    packages: ["Colis & livraisons", "Suivez les colis confiés à vos agences et chauffeurs.", "Enregistrer un colis", "Colis en transit"],
    trip: ["Trajet actif & GPS", "Votre position est partagée avec le dispatch lorsque vous êtes en service.", "Simuler coupure réseau", "Trajet en cours"],
    scan: ["Scan billet QR", "Vérifiez un billet passager avant l'embarquement.", "Ouvrir le scanner", "Derniers billets scannés"],
    expenses: ["Dépenses carburant", "Enregistrez vos achats de carburant pour le rapprochement corridor.", "Ajouter une dépense", "Cette semaine"],
    dispatch: ["Ordres de mission", "Préparez les affectations et suivez les véhicules.", "Nouvel ordre de mission", "Missions du jour"],
    returns: ["Bourse de retour à vide", "Trouvez du fret sur vos trajets retour — les tarifs privés restent confidentiels.", "Voir les offres", "Offres sur vos corridors"]
  }[state.view] || ["Espace Omnisuite", "Vos opérations, au même endroit.", "Continuer", "Activité"];
  return `<div class="page-content"><div class="welcome-row compact"><div><div class="eyebrow"><span class="eyebrow-line"></span> ${roleTitle().toUpperCase()}</div><h1>${details[0]}</h1><p>${details[1]}</p></div><div class="operation-actions"><button class="button button-dark" data-action="${state.view === "trip" ? "simulate-offline" : "generic"}">${details[2]} <span>↗</span></button>${state.view === "trip" ? '<button class="button button-outline" data-action="disable-gps">Désactiver le suivi GPS</button>' : ""}</div></div><div class="operation-grid"><section class="panel operation-card"><div class="panel-heading"><div><h2>${details[3]}</h2><p>Sahel Express · Aujourd'hui</p></div><span class="status-pill green"><i></i>En direct</span></div><div class="operation-empty"><span>${state.view === "trip" ? "⌁" : state.view === "scan" ? "▣" : "◈"}</span><b>${state.view === "trip" ? "Bamako → Ségou" : "Tout est prêt."}</b><p>${state.view === "trip" ? "SE 208 · Départ 09:00 · 3 h 20" : "Les données de démonstration sont chargées."}</p><div class="progress-track"><i style="width:${state.view === "trip" ? "62%" : "30%"}"></i></div><small>${state.view === "trip" ? "62 % du trajet · Dernière position synchronisée" : "Mise à jour à l'instant"}</small></div></section><section class="panel operation-side"><div class="panel-heading"><div><h2>Raccourcis</h2><p>Actions courantes</p></div></div><button class="shortcut" data-action="generic"><span>＋</span><b>Nouvelle opération</b><i>→</i></button><button class="shortcut" data-view="discussion"><span>◌</span><b>Contacter l'équipe</b><i>→</i></button><button class="shortcut" data-view="dashboard"><span>◫</span><b>Retour au tableau de bord</b><i>→</i></button><div class="offline-card"><span>↯</span><div><b>Mode hors ligne prêt</b><small>Les éléments attendront le serveur de synchronisation.</small></div><i class="online-indicator"></i></div></section></div><div class="demo-strip"><span>✦</span> Vue de démonstration <span class="strip-divider">·</span> Les opérations réalisées ici ne déclenchent pas de paiements réels.</div></div>`;
}
function render() {
  const body = ({ portal, dashboard, team, fleet, discussion, payments, billing })[state.view]?.() || otherPage();
  document.querySelector("#app").innerHTML = shell(body);
}
function toast(message) {
  const root = document.querySelector("#toasts");
  if (!root) return;
  const node = document.createElement("div");
  node.className = "toast";
  node.textContent = message;
  root.append(node);
  setTimeout(() => node.remove(), 3200);
}
function openDialog(markup) {
  const dialog = document.querySelector("#dialog");
  dialog.innerHTML = `${markup}<button class="modal-close" data-action="close-modal" aria-label="Fermer">×</button>`;
  dialog.showModal();
}
function bookingDialog(companySlug) {
  modalData = { company: allCompanies().find((item) => item.slug === companySlug) || company() };
  const item = modalData.company;
  openDialog(`<div class="modal-kicker">RÉSERVER UN VOYAGE</div><h2>Où souhaitez-vous aller ?</h2><p class="modal-subtitle">Choisissez votre trajet et votre siège.</p><form id="booking-form"><label>Trajet<select name="route">${item.routes.map((route) => `<option>${escapeHTML(route)}</option>`).join("")}</select></label><div class="modal-row"><label>Date<input type="date" name="date" value="${new Date().toISOString().slice(0, 10)}"></label><label>Passagers<select name="passengers"><option>1 passager</option><option>2 passagers</option><option>3 passagers</option></select></label></div><label>Choisir un siège</label><div class="seat-map">${Array.from({ length: 12 }, (_, i) => `<button type="button" class="seat ${i === 4 ? "seat-taken" : ""} ${i === 1 ? "seat-selected" : ""}" ${i === 4 ? "disabled" : ""} data-seat="${i + 1}">${i === 4 ? "×" : String(i + 1).padStart(2, "0")}</button>`).join("")}</div><div class="seat-legend"><span><i class="seat-free"></i> Disponible</span><span><i class="seat-current"></i> Votre siège</span><span><i class="seat-used"></i> Indisponible</span></div><div class="booking-summary"><span>${escapeHTML(item.name)} · Siège <b id="seat-choice">02</b></span><b>${money(item.price)}</b></div><button class="button button-dark full-button">Continuer vers le paiement <span>↗</span></button><small class="demo-disclaimer">Paiement de démonstration — aucun débit réel.</small></form>`);
}
function ticketDialog(item, route, seat) {
  const code = `OM-${Math.random().toString(36).slice(2, 8).toUpperCase()}`;
  openDialog(`<div class="ticket-head">${companyLogo(item)}<div><small>BILLET ÉMIS PAR</small><b>${escapeHTML(item.name)}</b></div><span class="ticket-check">✓</span></div><div class="ticket-title"><span>BILLET DE VOYAGE</span><h2>${escapeHTML(route)}</h2><p>Aujourd'hui · Départ 14:30</p></div><div class="ticket-details"><span><small>SIÈGE</small><b>${seat}</b></span><span><small>GARE</small><b>Gare de Sogoniko</b></span><span><small>VOYAGEUR</small><b>Passager démo</b></span></div><div class="qr-placeholder"><div>${qrSvg()}</div><small>Code billet · ${code}</small></div><button class="button button-dark full-button" data-action="contact-company">Contacter la compagnie <span>↗</span></button><p class="demo-disclaimer">Billet de démonstration — non valable pour embarquement.</p>`);
}
function qrSvg() {
  const cells = [[0,0],[1,0],[2,0],[0,1],[2,1],[0,2],[1,2],[2,2],[5,0],[6,0],[7,0],[5,1],[7,1],[5,2],[6,2],[7,2],[0,5],[1,5],[2,5],[0,6],[2,6],[0,7],[1,7],[2,7],[4,4],[6,4],[4,6],[5,7],[7,5],[6,6],[3,2],[4,1],[3,5],[5,4],[7,7],[3,7],[4,3],[2,4]];
  return `<svg viewBox="0 0 80 80" role="img" aria-label="Code QR de démonstration">${cells.map(([x, y]) => `<rect x="${x * 10}" y="${y * 10}" width="8" height="8" rx="1"/>`).join("")}</svg>`;
}
function companyDialog() {
  openDialog(`<div class="modal-kicker">BIENVENUE SUR OMNISUITE</div><h2>Faites grandir votre compagnie.</h2><p class="modal-subtitle">Créez votre espace en quelques minutes. 7 jours gratuits, sans carte bancaire.</p><form id="company-form"><div class="modal-row"><label>Nom du PDG / administrateur<input name="admin" required placeholder="Votre nom"></label><label>Adresse e-mail<input name="email" type="email" required placeholder="vous@compagnie.com"></label></div><label>Nom de la compagnie<input name="company" required placeholder="Ex. Sahel Express"></label><label>Logo de la compagnie <span class="field-help">PNG, JPG ou WebP · 500 Ko max.</span><input name="logo" id="company-logo-file" type="file" accept="image/png,image/jpeg,image/webp"><span id="logo-preview" class="logo-preview">Le logo s'affichera sur le billet.</span></label><label>Téléphone / WhatsApp du service client<input name="phone" required placeholder="+223 70 00 00 00"></label><label>Mot de passe<input name="password" type="password" minlength="8" required placeholder="8 caractères minimum"></label><button class="button button-dark full-button">Créer ma compagnie <span>↗</span></button><p class="form-terms">En continuant, vous acceptez nos conditions d'utilisation.</p></form>`);
}
function loginDialog() {
  openDialog(`<div class="modal-kicker">ESPACE COMPAGNIE</div><h2>Heureux de vous revoir.</h2><p class="modal-subtitle">Connectez-vous à votre espace Omnisuite.</p><form id="login-form"><label>E-mail professionnel<input name="email" type="email" required placeholder="vous@compagnie.com"></label><label>Mot de passe<input name="password" type="password" required placeholder="Votre mot de passe"></label><button class="button button-dark full-button">Se connecter <span>↗</span></button><p class="form-terms">Démo : choisissez un rôle pour découvrir l'espace.</p><label>Rôle de démonstration<select id="role-select"><option value="admin_societe">Administrateur société</option><option value="chef_agence">Chef d'agence</option><option value="chauffeur_convoyeur">Chauffeur-convoyeur</option><option value="dispatcheur">Dispatcheur</option></select></label></form>`);
}
function qrRoute(action) {
  const current = new Date();
  return current.toLocaleTimeString("fr-FR", { hour: "2-digit", minute: "2-digit" });
}
function queueOffline(item) {
  return new Promise((resolve) => {
    if (!("indexedDB" in window)) { resolve(false); return; }
    const request = indexedDB.open("omnisuite-offline", 1);
    request.onupgradeneeded = () => {
      if (!request.result.objectStoreNames.contains("outbox")) request.result.createObjectStore("outbox", { keyPath: "id", autoIncrement: true });
    };
    request.onsuccess = () => {
      const tx = request.result.transaction("outbox", "readwrite");
      tx.objectStore("outbox").add({ ...item, company_id: company().id, company_slug: company().slug, queued_at: new Date().toISOString() });
      tx.oncomplete = () => resolve(true);
      tx.onerror = () => resolve(false);
    };
    request.onerror = () => resolve(false);
  });
}
function syncQueue() {
  if (!navigator.onLine || !("indexedDB" in window)) return;
  const request = indexedDB.open("omnisuite-offline", 1);
  request.onsuccess = () => {
    const tx = request.result.transaction("outbox", "readonly");
    const pending = tx.objectStore("outbox").count();
    pending.onsuccess = () => {
      if (pending.result) toast(`${pending.result} élément(s) hors ligne en attente de synchronisation.`);
    };
  };
}
document.addEventListener("click", async (event) => {
  const target = event.target.closest("[data-view], [data-action], [data-tab], [data-currency], [data-seat]");
  if (!target) return;
  if (target.dataset.view) {
    if (target.dataset.view === "portal") state.view = "portal";
    else {
      if (state.view === "portal") state.role = "admin_societe";
      state.view = target.dataset.view;
    }
    save(); render(); window.scrollTo(0, 0); return;
  }
  if (target.dataset.tab) { activeTab = target.dataset.tab; render(); return; }
  if (target.dataset.currency) { state.currency = target.dataset.currency; save(); render(); return; }
  if (target.dataset.seat) {
    document.querySelectorAll(".seat").forEach((seat) => seat.classList.remove("seat-selected"));
    target.classList.add("seat-selected");
    const choice = document.querySelector("#seat-choice");
    if (choice) choice.textContent = String(target.dataset.seat).padStart(2, "0");
    return;
  }
  const action = target.dataset.action;
  if (action === "book") bookingDialog(target.dataset.company);
  else if (action === "company") companyDialog();
  else if (action === "login" || action === "profile") loginDialog();
  else if (action === "close-modal") document.querySelector("#dialog").close();
  else if (action === "search") {
    search.from = document.querySelector("#from-search")?.value.trim() || "";
    search.to = document.querySelector("#to-search")?.value.trim() || "";
    search.date = document.querySelector("#date-search")?.value || "";
    search.query = "";
    render(); document.querySelector("#companies")?.scrollIntoView({ behavior: "smooth" });
  } else if (action === "swap") {
    const from = document.querySelector("#from-search"), to = document.querySelector("#to-search");
    if (from && to) { [from.value, to.value] = [to.value, from.value]; [search.from, search.to] = [from.value, to.value]; }
  } else if (action === "show-all") {
    search = { from: "", to: "", date: "", query: "" }; render();
  } else if (action === "copy-link") {
    try { await navigator.clipboard.writeText("https://sahel-express.omnisuite.app/inscription"); toast("Lien d'inscription copié."); } catch { toast("Lien : sahel-express.omnisuite.app/inscription"); }
  } else if (action === "simulate-trial") {
    state.trialEnds = Date.now() - 1000; save();
    openDialog(`<div class="modal-kicker">VOTRE ESSAI EST TERMINÉ</div><h2>Continuez avec Omnisuite.</h2><p class="modal-subtitle">Vos données sont conservées. Choisissez un abonnement pour retrouver toutes les fonctionnalités.</p><div class="trial-modal-plan"><span>À partir de</span><b>5 000 FCFA <small>/ bus / mois</small></b></div><button class="button button-dark full-button" data-action="go-billing">Voir les abonnements <span>↗</span></button><p class="demo-disclaimer">Simulation de démonstration — vos modules restent accessibles dans cet aperçu.</p>`);
  } else if (action === "go-billing") { document.querySelector("#dialog").close(); state.view = "billing"; render(); }
  else if (action === "new-trip") toast("Formulaire de départ ajouté à la démo.");
  else if (action === "invite") toast("Lien d'inscription prêt à être partagé.");
  else if (action === "pin") { state.pinned = !state.pinned; save(); render(); }
  else if (action === "new-meeting") openDialog(`<div class="modal-kicker">VOTRE ÉQUIPE</div><h2>Créer une réunion</h2><form id="meeting-form"><label>Sujet<input name="subject" required placeholder="Ex. Point hebdomadaire"></label><div class="modal-row"><label>Date<input type="date" name="date" required></label><label>Heure<input type="time" name="time" required></label></div><label>Compte rendu / ordre du jour<textarea name="notes" placeholder="Quelques détails pour l'équipe…"></textarea></label><button class="button button-dark full-button">Créer la réunion <span>↗</span></button></form>`);
  else if (action === "attend") { target.textContent = "✓ Vous participez"; target.classList.add("attending"); toast("Votre participation est enregistrée."); }
  else if (action === "save-payments") toast("Paramètres enregistrés pour la démonstration.");
  else if (action === "subscribe") openDialog(`<div class="modal-kicker">ABONNEMENT OMNISUITE</div><h2>Finaliser votre abonnement</h2><p class="modal-subtitle">Choisissez votre moyen de paiement. La transaction est simulée.</p><div class="payment-choice">${["Orange Money", "Moov Money", "Wave", "Carte bancaire Visa / Mastercard", "Virement / dépôt manuel"].map((p) => `<label><input type="radio" name="subscription-payment" value="${p}"> ${p}</label>`).join("")}</div><button class="button button-dark full-button" data-action="confirm-subscription">Continuer <span>↗</span></button>`);
  else if (action === "confirm-subscription") { document.querySelector("#dialog").close(); toast("Paiement simulé. Aucun débit effectué."); }
  else if (action === "simulate-offline") { window.dispatchEvent(new Event("offline")); toast("Mode hors ligne simulé. Vos données sont mises en file d'attente."); }
  else if (action === "disable-gps") {
    state.reports.unshift({ title: "Suivi GPS désactivé", place: "SE 208 · dernière position connue : Bamako", time: `À l'instant · ${qrRoute()}`, kind: "critical" });
    save(); toast("Alerte critique envoyée au tableau de bord admin (simulation).");
  }
  else if (action === "location") toast("Position GPS jointe (position de démonstration).");
  else if (action === "attach") toast("Ajout de photo disponible en configuration réelle.");
  else if (action === "contact-company") { document.querySelector("#dialog").close(); toast(`Contactez ${modalData?.company.phone || company().phone}`); }
  else if (action === "menu") document.querySelector("#sidebar")?.classList.toggle("sidebar-open");
  else if (action === "generic") toast("Action de démonstration prête.");
});
document.addEventListener("change", (event) => {
  if (event.target.id === "company-logo-file") {
    const file = event.target.files?.[0];
    const preview = document.querySelector("#logo-preview");
    const form = event.target.form;
    if (!file || !preview || !form) return;
    if (!["image/png", "image/jpeg", "image/webp"].includes(file.type) || file.size > 500 * 1024) {
      event.target.value = "";
      delete form.dataset.logo;
      preview.textContent = "Format non pris en charge ou fichier supérieur à 500 Ko.";
      toast("Choisissez une image PNG, JPG ou WebP de 500 Ko maximum.");
      return;
    }
    readImageAsDataUrl(file).then((imageData) => {
      form.dataset.logo = imageData;
      preview.innerHTML = `<img src="${imageData}" alt="Aperçu du logo"><span>Logo prêt pour le billet.</span>`;
    }).catch((error) => toast(error.message));
  }
  if (event.target.matches("[data-status]")) {
    state.statusOverrides[event.target.dataset.status] = event.target.value;
    state.statusTimes[event.target.dataset.status] = `Modifié à ${qrRoute()}`;
    save(); render(); toast(`Statut mis à jour · ${qrRoute()}`);
  }
  if (event.target.id === "country-select") { localStorage.setItem("omni-country", event.target.value); render(); }
  if (event.target.id === "bus-count") {
    const price = Number(event.target.value) * 5000;
    const priceNode = document.querySelector('[data-price="0"]');
    if (priceNode) priceNode.textContent = state.currency === "FCFA" ? fmt(price) : (price / 610).toFixed(2);
  }
  if (event.target.id === "role-select") state.role = event.target.value;
});
document.addEventListener("submit", async (event) => {
  event.preventDefault();
  const form = event.target;
  if (form.id === "booking-form") {
    const data = new FormData(form);
    const route = data.get("route");
    const seat = document.querySelector("#seat-choice")?.textContent || "02";
    document.querySelector("#dialog").close();
    ticketDialog(modalData.company, route, seat);
  } else if (form.id === "company-form") {
    const data = new FormData(form);
    const name = String(data.get("company") || "").trim();
    const slug = name.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
    if (!slug || allCompanies().some((item) => item.slug === slug)) {
      toast("Ce nom produit un lien invalide ou déjà utilisé. Choisissez un autre nom.");
      return;
    }
    let logo = form.dataset.logo || null;
    const logoFile = form.elements.logo.files?.[0];
    if (logoFile) {
      if (!["image/png", "image/jpeg", "image/webp"].includes(logoFile.type) || logoFile.size > 500 * 1024) {
        toast("Choisissez une image PNG, JPG ou WebP de 500 Ko maximum.");
        return;
      }
      try {
        logo = await readImageAsDataUrl(logoFile);
      } catch (error) {
        toast(error.message);
        return;
      }
    }
    const initials = name.split(/\s+/).slice(0, 2).map((part) => part[0]).join("").toUpperCase();
    const companyCode = `OMN-${String(Math.floor(1000 + Math.random() * 9000))}`;
    state.companies.push({
      id: companyCode, slug, name, city: "À configurer", rating: "Nouveau", initials,
      color: "mint", routes: [], price: 0, phone: String(data.get("phone") || "").trim(),
      buses: 0, logo
    });
    state.company = slug;
    state.view = "dashboard";
    state.role = "admin_societe";
    save();
    document.querySelector("#dialog").close();
    toast("Compagnie de démonstration créée. Le logo apparaîtra sur son billet dans ce navigateur.");
    render();
  } else if (form.id === "login-form") {
    state.role = document.querySelector("#role-select")?.value || "admin_societe";
    state.view = state.role === "admin_societe" ? "dashboard" : navItems()[0][0];
    save(); document.querySelector("#dialog").close(); render();
  } else if (form.id === "chat-form") {
    const text = new FormData(form).get("message").trim();
    if (!text) return;
    const item = { type: "message", text, company_id: company().id, author: "Vous" };
    if (!navigator.onLine) await queueOffline(item);
    state.messages.push({ author: "Vous", initials: "AD", time: qrRoute(), text });
    save(); render(); if (!navigator.onLine) toast("Message ajouté à la file hors ligne.");
  } else if (form.id === "report-form") {
    const data = new FormData(form);
    const item = { type: "report", text: data.get("details"), category: data.get("category"), company_id: company().id };
    if (!navigator.onLine) await queueOffline(item);
    state.reports.unshift({ title: data.get("category"), place: "Position jointe · Bamako", time: "À l'instant", kind: "warning" });
    save(); render(); toast(navigator.onLine ? "Signalement partagé avec l'équipe." : "Signalement en attente de synchronisation.");
  } else if (form.id === "meeting-form") {
    document.querySelector("#dialog").close(); toast("Réunion créée et partagée avec l'équipe.");
  }
});
window.addEventListener("online", syncQueue);
window.addEventListener("offline", () => { queueOffline({ type: "offline-demo", company_id: company().id }); });
window.addEventListener("storage", (event) => { if (event.key === STORAGE_KEY) { state = { ...initialState, ...(readSaved() || {}) }; render(); } });
window.addEventListener("load", () => {
  if ("serviceWorker" in navigator) navigator.serviceWorker.register("./sw.js").catch(() => {});
  render();
});
    syncFromSupabase();
