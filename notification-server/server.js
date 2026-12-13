// BookBridge notification server.
//
// Watches Firestore and sends push notifications (Firebase Cloud Messaging):
//   - a buyer asks to reserve a book      -> notify the seller
//   - the seller accepts or rejects       -> notify the buyer
//   - someone cancels a reservation       -> notify the other person
//   - a new chat message                  -> notify the other person
//   - a new listing that matches a book alert -> notify the person who asked
//
// Run it on a computer that stays on and online (npm start).

import { readFileSync } from 'node:fs';
import { initializeApp, cert } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { getMessaging } from 'firebase-admin/messaging';

const keyPath = process.env.SERVICE_ACCOUNT_PATH ?? './serviceAccountKey.json';
let serviceAccount;
try {
  serviceAccount = JSON.parse(readFileSync(keyPath, 'utf8'));
} catch {
  console.error(`Could not read the service account key at ${keyPath}.`);
  console.error('Download it from Firebase console > Project settings > Service accounts.');
  process.exit(1);
}

initializeApp({ credential: cert(serviceAccount) });
const db = getFirestore();
const messaging = getMessaging();

const log = (...args) => console.log(new Date().toLocaleTimeString(), ...args);

const clip = (text, max = 100) => (text.length > max ? `${text.slice(0, max - 3)}...` : text);

// Sends one notification to every device that the user has signed in on.
async function notifyUser(uid, { title, body, data }) {
  const tokenCollection = db.collection('users').doc(uid).collection('tokens');
  const snapshot = await tokenCollection.get();
  const tokens = snapshot.docs.map((doc) => doc.id);
  if (tokens.length === 0) {
    log(`no device registered for ${uid}, skipped "${title}"`);
    return;
  }

  const result = await messaging.sendEachForMulticast({
    tokens,
    notification: { title, body },
    data, // all values must be strings
    android: { priority: 'high' },
  });

  // Forget devices that no longer exist.
  const dead = [];
  result.responses.forEach((response, i) => {
    if (response.success) return;
    const code = response.error?.code;
    if (
      code === 'messaging/registration-token-not-registered' ||
      code === 'messaging/invalid-registration-token'
    ) {
      dead.push(tokens[i]);
    } else {
      log(`send failed (${code})`);
    }
  });
  await Promise.all(dead.map((token) => tokenCollection.doc(token).delete()));

  log(`sent "${title}" to ${uid} (${result.successCount}/${tokens.length} devices)`);
}

// ------------------------------------------------------------ reservations
const lastStatus = new Map(); // reservation id -> last status we saw
let firstReservationSnapshot = true;

function describeReservationChange(id, r, before, change) {
  const data = { type: 'reservation', listingId: r.listingId, reservationId: id };
  const title = `"${r.listingTitle}"`;

  if (change.type === 'added' && r.status === 'pending') {
    return {
      to: r.sellerId,
      title: 'New reservation request',
      body: `${r.buyerName} wants to reserve ${title}`,
      data,
    };
  }
  if (change.type !== 'modified' || before === r.status) return null;

  if (r.status === 'accepted') {
    return { to: r.buyerId, title: 'Reservation accepted', body: `${r.sellerName} accepted your request for ${title}`, data };
  }
  if (r.status === 'rejected') {
    return { to: r.buyerId, title: 'Request declined', body: `${r.sellerName} declined your request for ${title}`, data };
  }
  if (r.status === 'cancelled') {
    // updatedBy tells us who cancelled, so only the other person is told.
    if (r.updatedBy === r.buyerId) {
      return { to: r.sellerId, title: 'Reservation cancelled', body: `${r.buyerName} cancelled the reservation for ${title}`, data };
    }
    if (r.updatedBy === r.sellerId) {
      return { to: r.buyerId, title: 'Reservation cancelled', body: `${r.sellerName} released the reservation for ${title}`, data };
    }
  }
  return null;
}

db.collection('reservations').onSnapshot(
  (snapshot) => {
    if (firstReservationSnapshot) {
      // Existing reservations are history, not news.
      snapshot.docs.forEach((doc) => lastStatus.set(doc.id, doc.get('status')));
      firstReservationSnapshot = false;
      log(`watching ${snapshot.size} reservations`);
      return;
    }
    for (const change of snapshot.docChanges()) {
      const id = change.doc.id;
      if (change.type === 'removed') {
        lastStatus.delete(id);
        continue;
      }
      const r = change.doc.data();
      const before = lastStatus.get(id);
      lastStatus.set(id, r.status);

      const note = describeReservationChange(id, r, before, change);
      if (note) {
        notifyUser(note.to, note).catch((e) => log('notify error:', e.message));
      }
    }
  },
  (error) => log('reservations listener error:', error.message),
);

// -------------------------------------------------------------------- chat
let firstMessageSnapshot = true;

db.collectionGroup('messages').onSnapshot(
  (snapshot) => {
    if (firstMessageSnapshot) {
      firstMessageSnapshot = false;
      log(`watching chat (${snapshot.size} earlier messages ignored)`);
      return;
    }
    for (const change of snapshot.docChanges()) {
      if (change.type !== 'added') continue;
      const message = change.doc.data();
      const reservationRef = change.doc.ref.parent.parent;

      reservationRef
        .get()
        .then((doc) => {
          const r = doc.data();
          if (!r) return;
          const fromBuyer = message.senderId === r.buyerId;
          const to = fromBuyer ? r.sellerId : r.buyerId;
          const senderName = fromBuyer ? r.buyerName : r.sellerName;
          return notifyUser(to, {
            title: senderName,
            body: clip(String(message.text ?? '')),
            data: { type: 'chat', listingId: r.listingId, reservationId: doc.id },
          });
        })
        .catch((e) => log('notify error:', e.message));
    }
  },
  (error) => log('chat listener error:', error.message),
);

// ------------------------------------------------------------ book alerts
// "Notify me when this book is listed": every new listing is checked against
// all alerts. Case and punctuation are ignored, and every word of the alert
// must appear in the title or author (or the ISBN must be the same).
const normalise = (text) =>
  String(text ?? '')
    .toLowerCase()
    .normalize('NFC')
    .replace(/[^\p{L}\p{M}\p{N}]+/gu, ' ')
    .trim();

function alertMatches(alert, listing, haystack) {
  if (alert.isbn && listing.isbn && alert.isbn === listing.isbn) return true;
  const words = normalise(alert.query).split(' ').filter(Boolean);
  return words.length > 0 && words.every((word) => haystack.includes(word));
}

async function notifyMatchingAlerts(listingId, listing) {
  const haystack = normalise(`${listing.title} ${listing.author}`);
  const alerts = await db.collectionGroup('bookAlerts').get();

  const matchesByUser = new Map(); // one notification per person
  for (const doc of alerts.docs) {
    const uid = doc.ref.parent.parent.id; // users/{uid}/bookAlerts/{id}
    if (uid === listing.sellerId) continue; // never tell sellers about their own listing
    if (!alertMatches(doc.data(), listing, haystack)) continue;
    if (!matchesByUser.has(uid)) matchesByUser.set(uid, []);
    matchesByUser.get(uid).push(doc.ref);
  }

  for (const [uid, refs] of matchesByUser) {
    await notifyUser(uid, {
      title: 'A book you wanted is available',
      body: `"${listing.title}" by ${listing.author} is listed for ${listing.currency ?? 'EGP'} ${listing.price} in ${listing.area}`,
      data: { type: 'listing', listingId },
    });
    await Promise.all(refs.map((ref) => ref.delete())); // each alert is used once
  }
}

let firstListingSnapshot = true;

db.collection('listings').onSnapshot(
  (snapshot) => {
    if (firstListingSnapshot) {
      firstListingSnapshot = false;
      log(`watching listings (${snapshot.size} existing)`);
      return;
    }
    for (const change of snapshot.docChanges()) {
      if (change.type !== 'added') continue;
      notifyMatchingAlerts(change.doc.id, change.doc.data()).catch((e) =>
        log('alert error:', e.message),
      );
    }
  },
  (error) => log('listings listener error:', error.message),
);

log('BookBridge notification server started. Press Ctrl+C to stop.');
