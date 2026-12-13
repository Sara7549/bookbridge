# BookBridge notification server

A small Node.js script that watches Firestore and sends push notifications
through Firebase Cloud Messaging. Firebase Cloud Functions would normally do
this job but need the paid Blaze plan, so the free Spark plan uses this script.

## Setup

1. Install Node.js 18 or newer.
2. In the Firebase console open Project settings > Service accounts and choose
   "Generate new private key". Save the file as `serviceAccountKey.json` in
   this folder. **Never commit this file**: it gives full access to the project.
3. In this folder run:

       npm install firebase-admin

## Run

       npm start

Keep it running while the app is used. Notifications are only sent while it is
running, and messages sent while it was stopped are not delivered later.

## Notifications sent

- A buyer asks to reserve a book: the seller is notified.
- The seller accepts or declines: the buyer is notified.
- A reservation is cancelled or released: the other person is notified.
- A new chat message: the other person is notified.
