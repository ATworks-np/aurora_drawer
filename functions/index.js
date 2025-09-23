/**
 * Import function triggers from their respective submodules:
 *
 * const {onCall} = require("firebase-functions/v2/https");
 * const {onDocumentWritten} = require("firebase-functions/v2/firestore");
 *
 * See a full list of supported triggers at https://firebase.google.com/docs/functions
 */

const {setGlobalOptions} = require("firebase-functions");
const {onRequest} = require("firebase-functions/https");
const logger = require("firebase-functions/logger");
const path = require("path");
const fs = require("fs");

// Limit concurrent instances
setGlobalOptions({ maxInstances: 5 });

// Helper: read prompt file once at cold start
const PROMPT_PATH = path.join(__dirname, "assets", "prompts", "image2lineart.txt");
let PROMPT_TEXT = "";
try {
  PROMPT_TEXT = fs.readFileSync(PROMPT_PATH, "utf8").trim();
} catch (e) {
  logger.error("Failed to load prompt file", { error: (e && e.message) || String(e), path: PROMPT_PATH });
}

// Second stage prompt: lineart -> rough
const PROMPT2_PATH = path.join(__dirname, "assets", "prompts", "lineart2rough.txt");
let PROMPT2_TEXT = "";
try {
  PROMPT2_TEXT = fs.readFileSync(PROMPT2_PATH, "utf8").trim();
} catch (e) {
  logger.error("Failed to load second prompt file", { error: (e && e.message) || String(e), path: PROMPT2_PATH });
}

// Cloud Function: Accepts an image (base64) and returns a generated line-art image using Vertex AI Imagen 3 edit
exports.create_rough = onRequest({ region: "us-central1", timeoutSeconds: 540, memory: "1GiB" }, async (req, res) => {
  // Basic CORS
  res.set("Access-Control-Allow-Origin", req.headers.origin || "*");
  res.set("Vary", "Origin");
  res.set("Access-Control-Allow-Methods", "POST, OPTIONS");
  res.set("Access-Control-Allow-Headers", "Content-Type, Authorization");
  if (req.method === "OPTIONS") {
    return res.status(204).send("");
  }

  if (req.method !== "POST") {
    return res.status(405).json({ error: "Method Not Allowed. Use POST." });
  }

  try {
    const contentType = req.headers["content-type"] || "";
    if (!contentType.includes("application/json")) {
      return res.status(400).json({ error: "Content-Type must be application/json" });
    }

    const { imageBase64, image, mimeType } = req.body || {};
    const b64 = imageBase64 || image;
    const inputMime = mimeType || "image/png";

    if (!b64 || typeof b64 !== "string") {
      return res.status(400).json({ error: "Request JSON must include 'imageBase64' (base64-encoded image)." });
    }
    if (!PROMPT_TEXT) {
      return res.status(500).json({ error: "Prompt file not found or empty.", path: PROMPT_PATH });
    }
    if (!PROMPT2_TEXT) {
      return res.status(500).json({ error: "Second prompt file not found or empty.", path: PROMPT2_PATH });
    }


    // Use official Gemini Node SDK (@google/genai) instead of REST
    const apiKey = process.env.GEMINI_API_KEY || process.env.GOOGLE_API_KEY || process.env.VERTEX_API_KEY || "AIzaSyDsg3coGrp5kt2xSroO_qsB1fGgQEDhZuM";
    const model = process.env.IMAGE_MODEL || "gemini-2.5-flash-image-preview";

    // Dynamic import works in CommonJS without changing module type
    const { GoogleGenAI } = await import("@google/genai");
    const ai = new GoogleGenAI({ apiKey });

    const genReq = {
      model,
      contents: [
        {
          role: "user",
          parts: [
            { text: PROMPT_TEXT },
            { inlineData: { mimeType: inputMime, data: b64 } },
          ],
        },
      ],
    };

    const response = await ai.models.generateContent(genReq);

    let outB64 = null;
    let outMime = "image/png";

    const candidates = (response && response.candidates) || [];
    for (const cand of candidates) {
      const parts = (cand && cand.content && cand.content.parts) || [];
      for (const p of parts) {
        if (p && p.inlineData && p.inlineData.data) {
          outB64 = p.inlineData.data;
          outMime = p.inlineData.mimeType || outMime;
          break;
        }
        if (p && p.inline_data && p.inline_data.data) {
          // Fallback if library returns snake_case
          outB64 = p.inline_data.data;
          outMime = p.inline_data.mime_type || outMime;
          break;
        }
      }
      if (outB64) break;
    }

    if (!outB64) {
      logger.error("Gemini SDK did not return an inline image in candidates.parts (stage 1)");
      return res.status(502).json({ error: "Gemini did not return an image for stage 1." });
    }

    // Stage 2: Apply lineart -> rough prompt to the stage-1 output image
    const genReq2 = {
      model,
      contents: [
        {
          role: "user",
          parts: [
            { text: PROMPT2_TEXT },
            { inlineData: { mimeType: outMime, data: outB64 } },
          ],
        },
      ],
    };

    const response2 = await ai.models.generateContent(genReq2);

    let out2B64 = null;
    let out2Mime = outMime || "image/png";

    const candidates2 = (response2 && response2.candidates) || [];
    for (const cand of candidates2) {
      const parts = (cand && cand.content && cand.content.parts) || [];
      for (const p of parts) {
        if (p && p.inlineData && p.inlineData.data) {
          out2B64 = p.inlineData.data;
          out2Mime = p.inlineData.mimeType || out2Mime;
          break;
        }
        if (p && p.inline_data && p.inline_data.data) {
          out2B64 = p.inline_data.data;
          out2Mime = p.inline_data.mime_type || out2Mime;
          break;
        }
      }
      if (out2B64) break;
    }

    if (!out2B64) {
      logger.error("Gemini SDK did not return an inline image in candidates.parts (stage 2)");
      return res.status(502).json({ error: "Gemini did not return an image for stage 2." });
    }

    // Return JSON with base64 from stage 2 (to keep CORS simple)
    return res.status(200).json({ imageBase64: out2B64, mimeType: out2Mime, modelUsed: model, stages: 2 });
  } catch (err) {
    logger.error("create_rough error", { error: err?.message, stack: err?.stack });
    const status = err?.code && Number.isInteger(err.code) ? err.code : 500;
    return res.status(status).json({ error: err?.message || "Internal Server Error" });
  }
});
