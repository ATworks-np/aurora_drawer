module.exports = {
  root: true,
  env: {
    node: true,
    es2022: true,
  },
  extends: [
    "google",
  ],
  parserOptions: {
    ecmaVersion: 2022,
    sourceType: "script",
  },
  rules: {
    // Relax style to avoid noisy predeploy failures
    "max-len": ["off"],
    "object-curly-spacing": ["off"],
    "quotes": ["off"],
  },
};
