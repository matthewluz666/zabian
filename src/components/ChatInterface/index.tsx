import { useRef, useEffect } from "react";
import { motion, AnimatePresence } from "framer-motion";
import { Mic, MicOff, Send, Zap } from "lucide-react";
import ReactMarkdown from "react-markdown";
import remarkGfm from "remark-gfm";
import { useZabianStore } from "@/store";
import { useVoice } from "@/hooks/useVoice";
import { useZabian } from "@/hooks/useZabian";
import VoiceWave from "@/components/VoiceWave";
import OrbCanvas from "@/components/OrbCore";
import type { Message } from "@/types";

function MessageBubble({ msg }: { msg: Message }) {
  const isUser = msg.role === "user";

  return (
    <motion.div
      initial={{ opacity: 0, y: 12, scale: 0.98 }}
      animate={{ opacity: 1, y: 0, scale: 1 }}
      transition={{ type: "spring", stiffness: 400, damping: 30 }}
      className={`flex ${isUser ? "justify-end" : "justify-start"} mb-4`}
    >
      {!isUser && (
        <div
          className="w-7 h-7 rounded-full mr-2.5 flex-shrink-0 flex items-center justify-center mt-0.5"
          style={{
            background: "radial-gradient(circle, #9D4EDD 0%, #6B21C8 100%)",
            boxShadow: "0 0 10px rgba(157,78,221,0.5)",
          }}
        >
          <span className="text-white text-xs font-display font-bold">Z</span>
        </div>
      )}

      <div
        className="max-w-lg rounded-2xl px-4 py-3 relative"
        style={
          isUser
            ? {
                background:
                  "linear-gradient(135deg, rgba(157,78,221,0.18), rgba(157,78,221,0.08))",
                border: "1px solid rgba(157,78,221,0.25)",
                borderBottomRightRadius: 6,
              }
            : {
                background:
                  "linear-gradient(135deg, rgba(255,255,255,0.05), rgba(255,255,255,0.02))",
                border: "1px solid rgba(255,255,255,0.08)",
                borderBottomLeftRadius: 6,
              }
        }
      >
        {msg.agentUsed && (
          <div
            className="flex items-center gap-1 mb-1.5"
            style={{ color: "rgba(157,78,221,0.7)" }}
          >
            <Zap size={10} />
            <span className="text-xs font-mono">{msg.agentUsed}</span>
          </div>
        )}

        <div
          className="text-sm leading-relaxed prose prose-invert prose-sm max-w-none"
          style={{ color: isUser ? "rgba(240,240,255,0.9)" : "rgba(240,240,255,0.85)" }}
        >
          <ReactMarkdown remarkPlugins={[remarkGfm]}>
            {msg.content}
          </ReactMarkdown>
        </div>

        <div
          className="text-right mt-1.5 text-xs font-mono"
          style={{ color: "rgba(240,240,255,0.2)" }}
        >
          {new Date(msg.timestamp).toLocaleTimeString([], {
            hour: "2-digit",
            minute: "2-digit",
          })}
        </div>
      </div>
    </motion.div>
  );
}

function TypingIndicator() {
  return (
    <motion.div
      initial={{ opacity: 0, y: 8 }}
      animate={{ opacity: 1, y: 0 }}
      exit={{ opacity: 0 }}
      className="flex items-center gap-2.5 mb-4"
    >
      <div
        className="w-7 h-7 rounded-full flex-shrink-0 flex items-center justify-center"
        style={{
          background: "radial-gradient(circle, #9D4EDD 0%, #6B21C8 100%)",
          boxShadow: "0 0 10px rgba(157,78,221,0.5)",
        }}
      >
        <span className="text-white text-xs font-display font-bold">Z</span>
      </div>
      <div
        className="px-4 py-3 rounded-2xl rounded-bl-md flex items-center gap-1.5"
        style={{
          background: "rgba(255,255,255,0.04)",
          border: "1px solid rgba(255,255,255,0.08)",
        }}
      >
        {[0, 1, 2].map((i) => (
          <motion.div
            key={i}
            className="w-1.5 h-1.5 rounded-full"
            style={{ background: "#9D4EDD" }}
            animate={{ opacity: [0.3, 1, 0.3], y: [0, -4, 0] }}
            transition={{
              duration: 1.2,
              repeat: Infinity,
              delay: i * 0.2,
            }}
          />
        ))}
      </div>
    </motion.div>
  );
}

export default function ChatInterface() {
  const { messages, orbMode, isListening, currentTranscript } = useZabianStore();
  const { sendMessage, inputText, setInputText } = useZabian();
  const { toggleListen } = useVoice();
  const scrollRef = useRef<HTMLDivElement>(null);
  const inputRef = useRef<HTMLInputElement>(null);

  const isThinking = orbMode === "thinking";

  useEffect(() => {
    scrollRef.current?.scrollTo({ top: scrollRef.current.scrollHeight, behavior: "smooth" });
  }, [messages, isThinking]);

  const handleSend = () => {
    if (!inputText.trim()) return;
    sendMessage(inputText);
    setInputText("");
  };

  const handleKeyDown = (e: React.KeyboardEvent) => {
    if (e.key === "Enter" && !e.shiftKey) {
      e.preventDefault();
      handleSend();
    }
  };

  return (
    <div className="flex h-full gap-0">
      {/* Left: Orb + voice */}
      <div
        className="flex-shrink-0 flex flex-col items-center justify-center relative"
        style={{ width: 280, borderRight: "1px solid rgba(255,255,255,0.06)" }}
      >
        <div className="w-64 h-64 relative">
          <OrbCanvas />
        </div>
        <div
          className="w-56 h-16 mt-2"
          style={{ opacity: isListening || orbMode === "speaking" ? 1 : 0.4 }}
        >
          <VoiceWave />
        </div>

        {/* Orb mode label */}
        <div
          className="mt-2 text-xs font-mono tracking-widest uppercase"
          style={{
            color:
              orbMode === "listening"
                ? "#00F0FF"
                : orbMode === "thinking"
                ? "#C77DFF"
                : orbMode === "speaking"
                ? "#9D4EDD"
                : "rgba(240,240,255,0.3)",
          }}
        >
          {orbMode}
        </div>

        {/* Transcript overlay */}
        <AnimatePresence>
          {currentTranscript && (
            <motion.div
              initial={{ opacity: 0, y: 8 }}
              animate={{ opacity: 1, y: 0 }}
              exit={{ opacity: 0 }}
              className="absolute bottom-4 left-4 right-4 px-3 py-2 rounded-xl text-center"
              style={{
                background: "rgba(0,240,255,0.06)",
                border: "1px solid rgba(0,240,255,0.15)",
              }}
            >
              <span className="text-xs font-mono italic" style={{ color: "#00F0FF" }}>
                "{currentTranscript}"
              </span>
            </motion.div>
          )}
        </AnimatePresence>
      </div>

      {/* Right: Messages + input */}
      <div className="flex-1 flex flex-col overflow-hidden">
        {/* Messages */}
        <div
          ref={scrollRef}
          className="flex-1 overflow-y-auto px-6 pt-6 pb-2"
          style={{ scrollBehavior: "smooth" }}
        >
          {messages.length === 0 && (
            <motion.div
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              className="flex flex-col items-center justify-center h-full gap-3 text-center"
            >
              <div
                className="text-4xl font-display font-bold tracking-widest"
                style={{
                  background: "linear-gradient(135deg, #9D4EDD, #00F0FF)",
                  WebkitBackgroundClip: "text",
                  WebkitTextFillColor: "transparent",
                }}
              >
                ZABIAN
              </div>
              <div
                className="text-sm font-mono"
                style={{ color: "rgba(240,240,255,0.3)" }}
              >
                The constellation that watches over you.
              </div>
              <div
                className="text-xs font-mono mt-2"
                style={{ color: "rgba(240,240,255,0.2)" }}
              >
                Say "Zabian" or type below to begin.
              </div>
            </motion.div>
          )}

          <AnimatePresence initial={false}>
            {messages.map((msg) => (
              <MessageBubble key={msg.id} msg={msg} />
            ))}
          </AnimatePresence>

          <AnimatePresence>
            {isThinking && <TypingIndicator />}
          </AnimatePresence>
        </div>

        {/* Input bar */}
        <div
          className="flex items-center gap-3 px-4 py-3 mx-4 mb-4 rounded-2xl"
          style={{
            background: "rgba(255,255,255,0.04)",
            border: "1px solid rgba(255,255,255,0.09)",
            backdropFilter: "blur(10px)",
          }}
        >
          <input
            ref={inputRef}
            value={inputText}
            onChange={(e) => setInputText(e.target.value)}
            onKeyDown={handleKeyDown}
            placeholder="Ask Zabian anything..."
            className="zabian-input flex-1 px-0 py-0 text-sm bg-transparent border-none outline-none"
            style={{ color: "rgba(240,240,255,0.9)" }}
          />

          {/* Voice button */}
          <motion.button
            onClick={toggleListen}
            whileHover={{ scale: 1.05 }}
            whileTap={{ scale: 0.95 }}
            className="w-8 h-8 rounded-xl flex items-center justify-center flex-shrink-0 transition-all duration-200"
            style={{
              background: isListening
                ? "rgba(0,240,255,0.15)"
                : "rgba(255,255,255,0.05)",
              border: isListening
                ? "1px solid rgba(0,240,255,0.3)"
                : "1px solid rgba(255,255,255,0.08)",
              color: isListening ? "#00F0FF" : "rgba(240,240,255,0.4)",
            }}
          >
            {isListening ? <MicOff size={14} /> : <Mic size={14} />}
          </motion.button>

          {/* Send button */}
          <motion.button
            onClick={handleSend}
            disabled={!inputText.trim()}
            whileHover={{ scale: 1.05 }}
            whileTap={{ scale: 0.95 }}
            className="w-8 h-8 rounded-xl flex items-center justify-center flex-shrink-0 transition-all duration-200"
            style={{
              background: inputText.trim()
                ? "linear-gradient(135deg, #9D4EDD, #6B21C8)"
                : "rgba(255,255,255,0.04)",
              border: inputText.trim()
                ? "1px solid rgba(157,78,221,0.4)"
                : "1px solid rgba(255,255,255,0.06)",
              color: inputText.trim() ? "white" : "rgba(240,240,255,0.2)",
              boxShadow: inputText.trim()
                ? "0 0 15px rgba(157,78,221,0.4)"
                : "none",
              cursor: inputText.trim() ? "pointer" : "default",
            }}
          >
            <Send size={13} />
          </motion.button>
        </div>
      </div>
    </div>
  );
}
