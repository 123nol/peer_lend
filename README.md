## Run the repayment preview locally

1. From the project root, start the Node.js server and leave it running:
   ```sh
   cd server
   node index.js
   ```
2. In a second terminal, from the project root, start Flutter in Chrome:
   ```sh
   flutter pub get
   flutter run -d chrome --web-hostname=127.0.0.1 --web-port=8082
   ```
3. In PeerLend, open **Offers → Create offer**. Enter 1,000 ETB, 12% annual interest, and 3 months. Tap **Preview repayment**. The expected total is 1,030.00 ETB. Preview does not publish the offer.

The local API listens on `http://127.0.0.1:8081`.