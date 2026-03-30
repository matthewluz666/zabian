import { useCallback, useEffect, useRef } from "react";
import { useZabianStore } from "@/store";
import { zabianWS } from "@/lib/websocket";

const WAKE_WORD_CHECK_INTERVAL = 300;
const SILENCE_THRESHOLD = 0.01;
const SILENCE_DURATION = 1500;

export function useVoice() {
  const {
    config,
    isListening,
    setIsListening,
    setOrbMode,
    setAudioLevel,
    setCurrentTranscript,
  } = useZabianStore();

  const streamRef = useRef<MediaStream | null>(null);
  const audioCtxRef = useRef<AudioContext | null>(null);
  const analyserRef = useRef<AnalyserNode | null>(null);
  const processorRef = useRef<ScriptProcessorNode | null>(null);
  const silenceTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const animFrameRef = useRef<number>(0);
  const isActiveRef = useRef(false);

  const stopListening = useCallback(() => {
    isActiveRef.current = false;
    setIsListening(false);
    setOrbMode("idle");
    setAudioLevel(0);

    cancelAnimationFrame(animFrameRef.current);

    if (processorRef.current) {
      processorRef.current.disconnect();
      processorRef.current = null;
    }
    if (analyserRef.current) {
      analyserRef.current.disconnect();
      analyserRef.current = null;
    }
    if (audioCtxRef.current) {
      audioCtxRef.current.close();
      audioCtxRef.current = null;
    }
    if (streamRef.current) {
      streamRef.current.getTracks().forEach((t) => t.stop());
      streamRef.current = null;
    }
    if (silenceTimerRef.current) {
      clearTimeout(silenceTimerRef.current);
    }

    // Notify backend
    zabianWS.send({ type: "voice_chunk", data: { end: true } });
  }, [setIsListening, setOrbMode, setAudioLevel]);

  const startListening = useCallback(async () => {
    if (!config.privacy.microphone_enabled) {
      console.warn("[Voice] Microphone disabled in settings");
      return;
    }

    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        audio: {
          echoCancellation: true,
          noiseSuppression: true,
          sampleRate: 16000,
          channelCount: 1,
        },
      });

      streamRef.current = stream;
      isActiveRef.current = true;
      setIsListening(true);
      setOrbMode("listening");

      const ctx = new AudioContext({ sampleRate: 16000 });
      audioCtxRef.current = ctx;

      const source = ctx.createMediaStreamSource(stream);
      const analyser = ctx.createAnalyser();
      analyser.fftSize = 512;
      analyser.smoothingTimeConstant = 0.8;
      analyserRef.current = analyser;

      // Script processor to stream PCM to backend
      const processor = ctx.createScriptProcessor(4096, 1, 1);
      processorRef.current = processor;

      processor.onaudioprocess = (e) => {
        if (!isActiveRef.current) return;
        const inputData = e.inputBuffer.getChannelData(0);
        const pcmData = new Int16Array(inputData.length);
        for (let i = 0; i < inputData.length; i++) {
          pcmData[i] = Math.max(-32768, Math.min(32767, inputData[i] * 32768));
        }
        zabianWS.sendAudioChunk(pcmData.buffer);

        // Silence detection
        const rms = Math.sqrt(
          inputData.reduce((sum, s) => sum + s * s, 0) / inputData.length
        );
        if (rms < SILENCE_THRESHOLD) {
          if (!silenceTimerRef.current) {
            silenceTimerRef.current = setTimeout(() => {
              stopListening();
            }, SILENCE_DURATION);
          }
        } else {
          if (silenceTimerRef.current) {
            clearTimeout(silenceTimerRef.current);
            silenceTimerRef.current = null;
          }
        }
      };

      source.connect(analyser);
      source.connect(processor);
      processor.connect(ctx.destination);

      // Audio level meter
      const dataArray = new Uint8Array(analyser.frequencyBinCount);
      const updateLevel = () => {
        if (!isActiveRef.current) return;
        analyser.getByteFrequencyData(dataArray);
        const avg = dataArray.reduce((s, v) => s + v, 0) / dataArray.length;
        setAudioLevel(avg / 255);
        animFrameRef.current = requestAnimationFrame(updateLevel);
      };
      updateLevel();

      // Notify backend that voice stream is starting
      zabianWS.send({ type: "voice_chunk", data: { start: true } });
    } catch (err) {
      console.error("[Voice] Microphone error:", err);
      setIsListening(false);
      setOrbMode("error");
      setTimeout(() => setOrbMode("idle"), 2000);
    }
  }, [config.privacy.microphone_enabled, setIsListening, setOrbMode, setAudioLevel, stopListening]);

  const toggleListen = useCallback(() => {
    if (isListening) {
      stopListening();
    } else {
      startListening();
    }
  }, [isListening, startListening, stopListening]);

  // Cleanup on unmount
  useEffect(() => {
    return () => {
      if (isActiveRef.current) stopListening();
    };
  }, [stopListening]);

  return { startListening, stopListening, toggleListen };
}
