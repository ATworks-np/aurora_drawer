# aurora_drawer

A drawing app with layers, undo/redo, eraser, image saving, and an AI Agent tab.

## .env configuration (Google AI Studio API key)
This app now uses the official `google_generative_ai` Dart SDK. Provide an API key via a `.env` file at the project root. Values are read using `flutter_dotenv`.

1. Create or edit `.env`:

   GEMINI_API_KEY="AIza..."               # Required
   # Optional model override (defaults to gemini-1.5-flash)
   GEMINI_MODEL="gemini-1.5-flash"

   Notes:
   - Keep quotes if your value contains special characters.

2. Ensure pubspec.yaml lists `.env` so it’s bundled (already configured):

   flutter:
     assets:
       - .env

3. Run the app normally:

   flutter run

If `GEMINI_API_KEY` is missing, the app will skip remote calls and simply show the input image in the Step 1 preview flow, so you can continue using the app without errors.

## Troubleshooting
- Unauthorized/Permission errors: Verify `GEMINI_API_KEY` is valid and enabled for the selected model.
- No output image: Ensure the chosen model supports image generation for your prompt. The app falls back to the input image if the response doesn’t include binary data.
- After editing `.env`, rebuild the app: `flutter clean && flutter pub get && flutter run`.

## Features
- Layered drawing with visibility toggle and reordering
- Pen/Eraser tools with undo/redo
- Save canvas as PNG to the app’s documents directory
- AI Agent tab with Step 1 sample flow and Gemini (Vertex AI) integration (uses .env)
