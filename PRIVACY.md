# Castiron Privacy Policy

**Effective date:** December 17, 2026
**Last updated:** December 17, 2026

Castiron ("Castiron", "the app", "we", "us") is an offline-first Android kitchen app for recipes, meal planning, pantry tracking, and shared grocery lists. It is free, open-source software maintained by Nolan Bragan (@ngbcoder) and contributors ([github.com/ngbcoder/Castiron](https://github.com/ngbcoder/Castiron)).

This policy explains what information Castiron handles, where it goes, and the choices you have. The short version:

- **Your data lives on your device first.** Recipes, pantry items, grocery lists, and meal plans are stored in a local database on your phone.
- **No ads, no analytics, no tracking.** Castiron does not include advertising SDKs, behavioral analytics, or cross-app tracking, and we do not sell your data.
- **The cloud is optional.** Data leaves your device only when you turn on a feature that needs a server (family sync, AI recipe import, barcode lookup, nutrition lookup, or calendar feeds).

---

## 1. Information stored on your device

If you only use Castiron locally, everything below stays on your device and is never sent to us:

- Recipes you create or import (titles, ingredients, instructions, notes, ratings, source URLs, photos)
- Cookbooks, categories, and tags
- Meal plans
- Pantry items (names, quantities, storage zones, expiration dates, barcodes)
- Grocery lists
- App settings and sync state

You can delete this data at any time by deleting items in the app, clearing the app's storage in Android settings, or uninstalling the app.

## 2. Features that use online services

The features below are optional. When you use one, the specific data described is sent to the service named. Features are rolled out over time; this section describes how Castiron is designed to work once each is available.

### 2.1 Account and family sync

Household sync lets you and people you invite share recipes, grocery lists, pantry items, and meal plans across devices.

- **What is sent:** Your account identifier, your household ID, household name, member list, and the recipes, grocery items, pantry items, and meal plan entries you sync.
- **Who processes it:** A serverless API hosted on **Vercel**, a database hosted on **Upstash (Redis)**, and an authentication provider (**Firebase Authentication or Supabase Authentication**, depending on the release you use) that verifies your identity.
- **Account data:** The authentication provider may process your email address or sign-in identifier and an authentication token.
- **Network data:** Our hosting and rate-limiting layers process your IP address to protect the service from abuse (for example, limiting requests per minute). We do not use IP addresses to build profiles.
- **Household members can see shared content.** Anyone you invite to your household can view and edit the synced data in it. Invite codes expire after 48 hours.

Sync is optional. If you never create or join a household, none of this data is sent.

### 2.2 AI recipe import

When you share a social post, caption, video transcript, clipboard text, or scanned text into Castiron to import a recipe, the text may be sent to our server and then to **Google's Gemini** API to extract a structured recipe.

- Only the content you choose to import is sent. Castiron does not scan your device for content to send.
- Do not import text containing sensitive personal information.
- Google processes this content under its own terms and privacy policy.

### 2.3 Barcode lookup (Open Food Facts)

When you scan a product barcode, the barcode is decoded **on your device** using Google ML Kit. The resulting barcode number is then sent to the **Open Food Facts** public API to look up the product name, brand, and package size. Your IP address is visible to Open Food Facts as part of the request.

### 2.4 Nutrition lookup (USDA FoodData Central)

If you request a nutritional breakdown, ingredient names from the recipe may be sent to the **USDA FoodData Central** API.

### 2.5 Calendar feed

If you enable the calendar feed, Castiron generates an `.ics` link for your household's meal plan so you can subscribe from Google Calendar, Apple Calendar, or Outlook. **Anyone who has the link can read the meal plan it contains**, and the calendar app you subscribe with will process the feed under its own policy. Treat the link like a password and regenerate or disable it if it is shared by mistake.

### 2.6 Web clipper

The in-app web clipper loads the recipe page you ask it to open and reads the recipe data on that page. The website you visit receives your request, including your IP address, as with any browser. Websites may set their own cookies.

### 2.7 Updates

If you install Castiron through Obtainium or download it from GitHub Releases, GitHub (and Obtainium, if used) will process request data such as your IP address under their own policies. Castiron itself does not phone home to check for updates.

## 3. Information processed on your device

Some features use device capabilities. This processing happens on your device and the data is not sent to us:

| Capability | Why Castiron uses it |
|---|---|
| **Camera** | Scanning barcodes and recipe text (on-device ML Kit OCR and barcode scanning) |
| **Microphone / speech recognition** | Hands-free Cook Mode voice commands ("next step", "set timer") |
| **Text-to-speech** | Reading recipe steps aloud |
| **Notifications, exact alarms, foreground service** | Kitchen timers that fire on time |
| **Wake lock** | Keeping the screen on during Cook Mode only |
| **Share target** | Receiving links, text, and images you share into Castiron |

You can deny or revoke these permissions in Android settings. Features that depend on a permission will not work without it. Note that Android's speech recognition service may process audio according to your device's speech provider settings.

## 4. What we do not collect

Castiron does not collect or sell:

- Advertising identifiers or behavioral analytics
- Your contacts, call history, SMS, or precise location
- Data for third-party advertising or marketing

## 5. How we use information

We use the information described above only to:

- Provide the features you use (storage, sync, import, lookup, timers)
- Secure the service, enforce rate limits, and prevent abuse
- Diagnose and fix problems you report to us

We do not use your recipes or household data to train AI models, and we do not sell or rent your information.

## 6. Sharing

We share information only:

- **With service providers** that run the features above (Vercel, Upstash, Firebase or Supabase, Google Gemini, Open Food Facts, USDA), solely to provide the feature you invoked
- **With your household members**, for data you place in a shared household
- **When legally required**, such as to respond to valid legal process, or to protect the rights, safety, and security of users or the service

## 7. Retention and deletion

- **Local data** remains until you delete it or uninstall the app.
- **Synced data** remains in the cloud while your household exists. You can delete items (deletions are synced), leave a household, or request deletion of your household and account data by contacting us (see Section 12). Deleted items may remain in backups or as deletion markers (tombstones) for a limited time needed to keep devices in sync.
- **Rate-limiting and server logs** are kept only for short periods needed to operate and secure the service.

## 8. Security

Data sent to Castiron's servers is transmitted over HTTPS, and requests are authenticated with signed tokens and checked against household membership. No method of storage or transmission is perfectly secure, and Castiron is early-stage software, so we cannot guarantee absolute security. Keep your device updated and protect your sign-in credentials and invite links.

## 9. Children's privacy

Castiron is not directed to children under 13 (or the minimum age required in your country), and we do not knowingly collect personal information from them. If you believe a child has provided personal information through the service, contact us and we will delete it.

## 10. Your rights and choices

Depending on where you live (for example the EEA, UK, or California), you may have the right to access, correct, delete, or export your personal information, to object to or restrict certain processing, and to withdraw consent. Because most Castiron data is on your device, you can exercise most of these directly in the app. For data held in the cloud, contact us (Section 12) and we will respond within a reasonable time and as required by applicable law.

You can also: turn off sync by leaving your household, avoid AI import and barcode lookup, deny device permissions, and disable calendar feeds.

## 11. International transfers and changes

Our service providers may process data in the United States and other countries. By using online features, you understand your data may be transferred to and processed in those locations.

We may update this policy as Castiron evolves. We will update the "Last updated" date above, and for material changes we will provide notice in the app or repository. Continued use after an update means you accept the revised policy. The full history of this file is available in the repository's commit log.

## 12. Contact

Questions,requests, or concerns: open an issue at [github.com/ngbcoder/Castiron/issues](https://github.com/ngbcoder/Castiron/issues) or email **[your-contact-email]**.
