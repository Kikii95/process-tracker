/** @type {import('tailwindcss').Config} */
export default {
  content: ["./index.html", "./src/**/*.{js,ts,jsx,tsx}"],
  theme: {
    extend: {
      colors: {
        surface: {
          DEFAULT: "#0d0d0d",
          50: "#1a1a1a",
          100: "#262626",
          200: "#333333",
        },
        accent: {
          DEFAULT: "#22c55e",
          dim: "#16a34a",
          bright: "#4ade80",
        },
        danger: {
          DEFAULT: "#ef4444",
          dim: "#dc2626",
        },
        warning: {
          DEFAULT: "#f59e0b",
          dim: "#d97706",
        },
      },
      fontFamily: {
        mono: ["JetBrains Mono", "Fira Code", "Consolas", "monospace"],
      },
    },
  },
  plugins: [],
};
