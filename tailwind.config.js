/** @type {import('tailwindcss').Config} */
export default {
  darkMode: ["class"],
  content: ["./index.html", "./src/**/*.{js,ts,jsx,tsx}"],
  theme: {
    extend: {
      colors: {
        space: {
          black: "#0A0A0A",
          deep: "#0D0D1A",
          card: "#111127",
        },
        nebula: {
          purple: "#9D4EDD",
          dim: "#6B21C8",
          bright: "#C77DFF",
          glow: "rgba(157,78,221,0.4)",
        },
        cosmic: {
          cyan: "#00F0FF",
          dim: "#00B8C8",
          glow: "rgba(0,240,255,0.3)",
        },
        star: {
          white: "#F0F0FF",
          dim: "rgba(240,240,255,0.6)",
          faint: "rgba(240,240,255,0.15)",
        },
      },
      fontFamily: {
        display: ["'Space Grotesk'", "sans-serif"],
        body: ["'Inter'", "sans-serif"],
        mono: ["'JetBrains Mono'", "monospace"],
      },
      backgroundImage: {
        "space-gradient":
          "radial-gradient(ellipse at 50% 0%, #1A0A2E 0%, #0A0A0A 60%)",
        "nebula-glow":
          "radial-gradient(circle, rgba(157,78,221,0.15) 0%, transparent 70%)",
        "cyan-glow":
          "radial-gradient(circle, rgba(0,240,255,0.1) 0%, transparent 70%)",
        "card-glass":
          "linear-gradient(135deg, rgba(255,255,255,0.05) 0%, rgba(255,255,255,0.02) 100%)",
      },
      animation: {
        "pulse-slow": "pulse 4s cubic-bezier(0.4, 0, 0.6, 1) infinite",
        "spin-slow": "spin 20s linear infinite",
        "float": "float 6s ease-in-out infinite",
        "glow-pulse": "glowPulse 3s ease-in-out infinite",
        "orb-breathe": "orbBreathe 4s ease-in-out infinite",
        "star-twinkle": "starTwinkle 2s ease-in-out infinite alternate",
        "slide-up": "slideUp 0.4s cubic-bezier(0.16, 1, 0.3, 1)",
        "fade-in": "fadeIn 0.3s ease-out",
      },
      keyframes: {
        float: {
          "0%, 100%": { transform: "translateY(0px)" },
          "50%": { transform: "translateY(-10px)" },
        },
        glowPulse: {
          "0%, 100%": {
            boxShadow:
              "0 0 20px rgba(157,78,221,0.3), 0 0 40px rgba(157,78,221,0.1)",
          },
          "50%": {
            boxShadow:
              "0 0 40px rgba(157,78,221,0.6), 0 0 80px rgba(157,78,221,0.2)",
          },
        },
        orbBreathe: {
          "0%, 100%": { transform: "scale(1)", opacity: "0.9" },
          "50%": { transform: "scale(1.05)", opacity: "1" },
        },
        starTwinkle: {
          from: { opacity: "0.4", transform: "scale(0.8)" },
          to: { opacity: "1", transform: "scale(1.2)" },
        },
        slideUp: {
          from: { opacity: "0", transform: "translateY(20px)" },
          to: { opacity: "1", transform: "translateY(0)" },
        },
        fadeIn: {
          from: { opacity: "0" },
          to: { opacity: "1" },
        },
      },
      backdropBlur: {
        xs: "2px",
      },
      boxShadow: {
        "nebula-sm": "0 0 10px rgba(157,78,221,0.3)",
        nebula: "0 0 20px rgba(157,78,221,0.4), 0 0 40px rgba(157,78,221,0.1)",
        "nebula-lg":
          "0 0 40px rgba(157,78,221,0.5), 0 0 80px rgba(157,78,221,0.2)",
        "cyan-sm": "0 0 10px rgba(0,240,255,0.3)",
        cyan: "0 0 20px rgba(0,240,255,0.4), 0 0 40px rgba(0,240,255,0.1)",
        "glass-inset": "inset 0 1px 0 rgba(255,255,255,0.1)",
      },
      borderColor: {
        glass: "rgba(255,255,255,0.08)",
        "glass-bright": "rgba(255,255,255,0.15)",
        nebula: "rgba(157,78,221,0.3)",
        cyan: "rgba(0,240,255,0.3)",
      },
    },
  },
  plugins: [],
};
