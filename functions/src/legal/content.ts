/**
 * Pages légales (français et anglais). Que des faits vérifiés dans le code et la configuration.
 * Tout changement de fond : nouvelle date ici ET nouvelle ligne dans `public.legal_versions`.
 */
export const LEGAL_VERSION = "2026-12-30";
export const LEGAL_PAGES = ["terms", "privacy", "notice"] as const;
export type LegalPage = (typeof LEGAL_PAGES)[number];
export type LegalLang = "fr" | "en";

export interface LegalText {
  title: string;
  lead: string;
  sections: { title: string; html: string }[];
}

const mail = '<a href="mailto:contact@kete.digital">contact@kete.digital</a>';
const list = (...items: string[]) => `<ul>${items.map((i) => `<li>${i}</li>`).join("")}</ul>`;

export const legalTexts: Record<LegalLang, Record<LegalPage, LegalText>> = {
  fr: {
    terms: {
      title: "Conditions d'utilisation",
      lead: "Les règles pour acheter, vendre, livrer et publier avec DYM. Tu les acceptes en créant ton compte.",
      sections: [
        { title: "Ce que fait DYM", html: `<p>DYM met en relation des clientes et des clients avec des boutiques de produits alimentaires et d'ustensiles de cuisine, et avec des livreurs. DYM est édité par Kete (${mail}). La boutique vend le produit ; elle est responsable de sa qualité, de sa description et de son prix.</p>` },
        { title: "Ton compte", html: list("Donne des informations exactes et garde l'accès à ton email ou à ton téléphone.", "Un compte sert à une seule personne. Tu réponds de ce qui est fait avec le tien.", "Tu peux supprimer ton compte dans « Moi ».") },
        { title: "Commander et payer", html: list("Le prix des produits, la livraison et le total sont affichés avant de confirmer.", "Les moyens de paiement disponibles sont ceux affichés au moment de payer.", "Un moyen signalé « simulé » ou « essai » dans l'app ne déplace pas d'argent réel.", "La boutique peut refuser une commande, par exemple si un produit manque. Tu peux annuler tant que la préparation n'a pas commencé.") },
        { title: "Livraison et problème", html: list("L'heure affichée est une estimation, pas une garantie.", "Donne ton code de remise seulement quand tu as reçu ta commande.", "En cas de produit manquant ou abîmé, signale-le depuis la commande : la boutique répond, puis l'équipe DYM peut trancher.") },
        { title: "Vendre et livrer", html: list("Vends seulement des produits que tu as le droit de vendre, avec des photos et des prix exacts.", "Respecte les règles d'hygiène et de sécurité de ton pays.", "Les livreurs respectent le code de la route et remettent l'argent encaissé pour les boutiques.") },
        { title: "Ce que tu publies", html: "<p>Tes photos, vidéos, recettes et avis restent à toi. Tu autorises DYM à les afficher dans ses apps. Les contenus illégaux, trompeurs, haineux ou qui ne t'appartiennent pas sont interdits et peuvent être retirés.</p>" },
        { title: "Suspension", html: `<p>Nous pouvons suspendre un compte en cas de fraude, de danger ou de non-respect de ces règles. Pour contester, écris à ${mail}.</p>` },
        { title: "Responsabilité", html: "<p>Nous faisons fonctionner DYM avec soin, mais une panne reste possible. Ces conditions ne retirent aucun droit que la loi de ton pays te donne.</p>" },
        { title: "Changements et désaccord", html: `<p>La date en haut de la page indique la version en vigueur. En cas de désaccord, écris d'abord à ${mail} pour chercher une solution. À défaut, le droit du pays où Kete exerce son activité s'applique, sous réserve des règles obligatoires de ton pays.</p>` },
      ],
    },
    privacy: {
      title: "Confidentialité",
      lead: "Les données que DYM utilise, pourquoi, et comment garder la main dessus.",
      sections: [
        { title: "L'essentiel", html: list("Tes données servent à faire fonctionner DYM. Nous ne les vendons pas.", "Ton email n'est montré à personne.", "La base de données est hébergée à Francfort, en Allemagne.") },
        { title: "Les données utilisées", html: list("<strong>Compte :</strong> prénom, email ou téléphone, quartier, langue, date d'acceptation des conditions.", "<strong>Commandes :</strong> produits, adresse, instructions, montants, statut, avis et problèmes signalés.", "<strong>Messages et contenus :</strong> messages avec les boutiques, photos, vidéos, recettes.", "<strong>Position :</strong> pour montrer les boutiques qui livrent un lieu et remplir ton adresse, si tu l'autorises. Le lieu choisi est gardé sur ton téléphone. Celle du livreur sert à suivre une livraison en cours.", "<strong>Micro et photos :</strong> seulement quand tu utilises la recherche vocale, un appel ou l'appareil photo.", "<strong>Usage et erreurs :</strong> actions dans l'app et rapports techniques, pour corriger et améliorer DYM.") },
        { title: "Pourquoi", html: list("Exécuter tes commandes et tes paiements.", "Te prévenir de l'avancement.", "Te proposer des boutiques proches et des produits utiles.", "Éviter la fraude et régler les problèmes.") },
        { title: "Qui les reçoit", html: `<p>La boutique et le livreur voient ce qu'il faut pour préparer et livrer ta commande. Des prestataires traitent aussi des données pour nous, selon les fonctions utilisées :</p>${list("Neon : base de données, connexion et fichiers.", "Google : connexion avec Google et notifications (Firebase).", "OpenAI : recherche vocale, propositions de courses et aide à la création de fiches produits.", "LiveKit : appels dans l'app.", "Moneroo : paiements en ligne, quand ils sont proposés.", "Bunny : lecture des vidéos.", "OpenFreeMap et OSRM : carte et itinéraires.", "Sentry : rapports d'erreurs techniques.")}<p>Certains sont situés hors de ton pays ou de l'Union européenne.</p>` },
        { title: "Combien de temps", html: "<p>Tes données sont gardées tant que ton compte existe. À la suppression du compte, ton profil et les données qui lui sont liées sont effacés. Il faut d'abord terminer les commandes en cours et vider le solde. Si des mouvements d'argent ou des ventes empêchent la suppression automatique, écris-nous : ces écritures comptables peuvent devoir être conservées.</p>" },
        { title: "Tes droits", html: `<p>Tu peux modifier ton prénom et ta langue, régler tes notifications et supprimer ton compte dans « Moi ». Pour obtenir une copie, corriger ou effacer d'autres données, écris à ${mail}. Tu peux aussi saisir l'autorité de protection des données de ton pays.</p>` },
        { title: "Cookies", html: "<p>Ces pages ne déposent aucun cookie. L'app garde sur ton appareil ta session, ton quartier et tes réglages.</p>" },
      ],
    },
    notice: {
      title: "Mentions légales",
      lead: "Qui édite DYM, où l'app est hébergée et comment nous joindre.",
      sections: [
        { title: "Éditeur", html: `<p>DYM est édité par <strong>Kete</strong> (<a href="https://kete.digital">kete.digital</a>), activité exercée en indépendant.</p><p>Contact : ${mail}</p>` },
        { title: "Hébergement", html: "<p>Base de données, fichiers et services : Neon, Inc., centre de données de Francfort, Allemagne.</p>" },
        { title: "Signaler un contenu ou une faille", html: `<p>Utilise « Signaler » dans l'app, ou écris à ${mail}.</p>` },
      ],
    },
  },
  en: {
    terms: {
      title: "Terms of use",
      lead: "The rules for buying, selling, delivering and posting with DYM. You accept them when you create your account.",
      sections: [
        { title: "What DYM does", html: `<p>DYM connects customers with shops selling food and kitchenware, and with couriers. DYM is published by Kete (${mail}). The shop sells the product and is responsible for its quality, description and price.</p>` },
        { title: "Your account", html: list("Give accurate information and keep access to your email or phone.", "An account is for one person. You answer for what is done with yours.", "You can delete your account in “Me”.") },
        { title: "Ordering and paying", html: list("Product prices, delivery and the total are shown before you confirm.", "The payment methods available are those shown when you pay.", "A method marked “simulated” or “trial” in the app moves no real money.", "The shop can refuse an order, for instance if a product is missing. You can cancel until preparation starts.") },
        { title: "Delivery and problems", html: list("The time shown is an estimate, not a guarantee.", "Give your handover code only once you have received your order.", "If a product is missing or damaged, report it from the order: the shop answers, then the DYM team can decide.") },
        { title: "Selling and delivering", html: list("Only sell products you are allowed to sell, with accurate photos and prices.", "Follow the hygiene and safety rules of your country.", "Couriers follow traffic rules and hand over the cash collected for shops.") },
        { title: "What you post", html: "<p>Your photos, videos, recipes and reviews remain yours. You allow DYM to show them in its apps. Content that is illegal, misleading, hateful or not yours is forbidden and may be removed.</p>" },
        { title: "Suspension", html: `<p>We may suspend an account in case of fraud, danger or breach of these rules. To contest it, write to ${mail}.</p>` },
        { title: "Liability", html: "<p>We run DYM with care, but outages can happen. These terms take away none of the rights your country's law gives you.</p>" },
        { title: "Changes and disagreements", html: `<p>The date at the top shows the version in force. If you disagree, first write to ${mail} to look for a solution. Otherwise the law of the country where Kete operates applies, subject to the mandatory rules of your country.</p>` },
      ],
    },
    privacy: {
      title: "Privacy",
      lead: "The data DYM uses, why, and how you stay in control.",
      sections: [
        { title: "In short", html: list("Your data is used to run DYM. We do not sell it.", "Your email is shown to no one.", "The database is hosted in Frankfurt, Germany.") },
        { title: "The data used", html: list("<strong>Account:</strong> first name, email or phone, area, language, date you accepted the terms.", "<strong>Orders:</strong> products, address, instructions, amounts, status, reviews and reported problems.", "<strong>Messages and content:</strong> messages with shops, photos, videos, recipes.", "<strong>Location:</strong> to show the shops that deliver to a place and fill in your address, if you allow it. The place you choose is kept on your phone. The courier's location is used to track a delivery in progress.", "<strong>Microphone and photos:</strong> only when you use voice search, a call or the camera.", "<strong>Usage and errors:</strong> actions in the app and technical reports, to fix and improve DYM.") },
        { title: "Why", html: list("To carry out your orders and payments.", "To tell you how they progress.", "To suggest nearby shops and useful products.", "To prevent fraud and solve problems.") },
        { title: "Who receives it", html: `<p>The shop and the courier see what they need to prepare and deliver your order. Providers also process data for us, depending on the features used:</p>${list("Neon: database, sign-in and files.", "Google: sign-in with Google and notifications (Firebase).", "OpenAI: voice search, shopping suggestions and help creating product sheets.", "LiveKit: calls in the app.", "Moneroo: online payments, when offered.", "Bunny: video playback.", "OpenFreeMap and OSRM: map and routes.", "Sentry: technical error reports.")}<p>Some are located outside your country or the European Union.</p>` },
        { title: "How long", html: "<p>Your data is kept as long as your account exists. When you delete it, your profile and the data linked to it are erased. Orders in progress must be finished and the balance emptied first. If money movements or sales prevent automatic deletion, write to us: these accounting entries may have to be kept.</p>" },
        { title: "Your rights", html: `<p>You can change your first name and language, set your notifications and delete your account in “Me”. For a copy, a correction or the erasure of other data, write to ${mail}. You can also contact your country's data protection authority.</p>` },
        { title: "Cookies", html: "<p>These pages set no cookies. The app keeps your session, your area and your settings on your device.</p>" },
      ],
    },
    notice: {
      title: "Legal notice",
      lead: "Who publishes DYM, where it is hosted and how to reach us.",
      sections: [
        { title: "Publisher", html: `<p>DYM is published by <strong>Kete</strong> (<a href="https://kete.digital">kete.digital</a>), run as an independent business.</p><p>Contact: ${mail}</p>` },
        { title: "Hosting", html: "<p>Database, files and services: Neon, Inc., Frankfurt data centre, Germany.</p>" },
        { title: "Report content or a security flaw", html: `<p>Use “Report” in the app, or write to ${mail}.</p>` },
      ],
    },
  },
};
