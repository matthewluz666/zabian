import { useEffect, useRef } from "react";
import { useZabianStore } from "@/store";

export default function VoiceWave() {
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const animRef = useRef<number>(0);
  const { orbMode, audioLevel, isListening, isSpeaking } = useZabianStore();

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext("2d");
    if (!ctx) return;

    const BAR_COUNT = 48;
    const phases = Array.from({ length: BAR_COUNT }, (_, i) => (i / BAR_COUNT) * Math.PI * 2);

    const isActive = isListening || isSpeaking;
    const primaryColor =
      orbMode === "listening"
        ? "#00F0FF"
        : orbMode === "speaking"
        ? "#C77DFF"
        : "#9D4EDD";

    const draw = (timestamp: number) => {
      const W = canvas.width;
      const H = canvas.height;
      ctx.clearRect(0, 0, W, H);

      const centerX = W / 2;
      const centerY = H / 2;
      const t = timestamp / 1000;
      const baseAmplitude = isActive ? (0.25 + audioLevel * 0.55) : 0.06;

      for (let i = 0; i < BAR_COUNT; i++) {
        const angle = (i / BAR_COUNT) * Math.PI * 2;
        const phase = phases[i];
        const amp =
          baseAmplitude *
          (0.5 + 0.5 * Math.sin(t * 3.5 + phase) + 0.3 * Math.sin(t * 7 + phase * 1.7));

        const innerR = 44;
        const outerR = innerR + amp * 36;

        const x1 = centerX + Math.cos(angle) * innerR;
        const y1 = centerY + Math.sin(angle) * innerR;
        const x2 = centerX + Math.cos(angle) * outerR;
        const y2 = centerY + Math.sin(angle) * outerR;

        const alpha = isActive ? 0.7 + amp * 0.6 : 0.25;

        ctx.beginPath();
        ctx.moveTo(x1, y1);
        ctx.lineTo(x2, y2);

        const grad = ctx.createLinearGradient(x1, y1, x2, y2);
        grad.addColorStop(0, `${primaryColor}00`);
        grad.addColorStop(0.5, `${primaryColor}${Math.floor(alpha * 255).toString(16).padStart(2, "0")}`);
        grad.addColorStop(1, `${primaryColor}00`);

        ctx.strokeStyle = grad;
        ctx.lineWidth = 2;
        ctx.lineCap = "round";
        ctx.stroke();
      }

      // Center dot
      ctx.beginPath();
      ctx.arc(centerX, centerY, isActive ? 4 + audioLevel * 4 : 3, 0, Math.PI * 2);
      ctx.fillStyle = primaryColor;
      ctx.globalAlpha = 0.8;
      ctx.fill();
      ctx.globalAlpha = 1;

      animRef.current = requestAnimationFrame(draw);
    };

    animRef.current = requestAnimationFrame(draw);
    return () => cancelAnimationFrame(animRef.current);
  }, [orbMode, audioLevel, isListening, isSpeaking]);

  // Resize observer
  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const ro = new ResizeObserver(() => {
      canvas.width = canvas.offsetWidth * window.devicePixelRatio;
      canvas.height = canvas.offsetHeight * window.devicePixelRatio;
    });
    ro.observe(canvas);
    return () => ro.disconnect();
  }, []);

  return (
    <canvas
      ref={canvasRef}
      className="w-full h-full"
      style={{ imageRendering: "pixelated" }}
    />
  );
}
