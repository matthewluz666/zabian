import { useEffect } from "react";
import { AnimatePresence, motion } from "framer-motion";
import { useZabianStore } from "@/store";
import { useZabian } from "@/hooks/useZabian";
import Dashboard from "@/components/Dashboard";
import ChatInterface from "@/components/ChatInterface";
import Settings from "@/components/Settings";
import Sidebar from "@/components/Sidebar";
import TitleBar from "@/components/TitleBar";
import StarField from "@/components/StarField";
import MemoryExplorer from "@/components/MemoryExplorer";
import StatusBar from "@/components/StatusBar";

export default function App() {
  const { currentView, sidebarOpen } = useZabianStore();
  const { initializeConnection } = useZabian();

  useEffect(() => {
    const cleanup = initializeConnection();
    return () => {
      cleanup.then((unsub) => unsub?.()).catch(() => {});
    };
  }, [initializeConnection]);

  const viewMap: Record<string, React.ReactElement> = {
    dashboard: <Dashboard />,
    chat: <ChatInterface />,
    memory: <MemoryExplorer />,
    settings: <Settings />,
  };

  return (
    <div className="flex flex-col w-full h-screen bg-space-black overflow-hidden">
      <StarField />

      {/* Background radial glows */}
      <div
        className="fixed pointer-events-none"
        style={{
          top: "-20%",
          left: "30%",
          width: "60vw",
          height: "60vw",
          background:
            "radial-gradient(circle, rgba(157,78,221,0.06) 0%, transparent 65%)",
          zIndex: 0,
        }}
      />
      <div
        className="fixed pointer-events-none"
        style={{
          bottom: "-10%",
          right: "10%",
          width: "40vw",
          height: "40vw",
          background:
            "radial-gradient(circle, rgba(0,240,255,0.04) 0%, transparent 65%)",
          zIndex: 0,
        }}
      />

      {/* Window chrome */}
      <TitleBar />

      <div className="flex flex-1 overflow-hidden relative z-10">
        {/* Sidebar */}
        <AnimatePresence initial={false}>
          {sidebarOpen && (
            <motion.div
              key="sidebar"
              initial={{ width: 0, opacity: 0 }}
              animate={{ width: 240, opacity: 1 }}
              exit={{ width: 0, opacity: 0 }}
              transition={{ type: "spring", stiffness: 300, damping: 30 }}
              className="flex-shrink-0 overflow-hidden"
            >
              <Sidebar />
            </motion.div>
          )}
        </AnimatePresence>

        {/* Main Content */}
        <main className="flex-1 overflow-hidden relative">
          <AnimatePresence mode="wait">
            <motion.div
              key={currentView}
              initial={{ opacity: 0, y: 12 }}
              animate={{ opacity: 1, y: 0 }}
              exit={{ opacity: 0, y: -8 }}
              transition={{ duration: 0.25, ease: [0.16, 1, 0.3, 1] }}
              className="w-full h-full"
            >
              {viewMap[currentView] ?? <Dashboard />}
            </motion.div>
          </AnimatePresence>
        </main>
      </div>

      <StatusBar />
    </div>
  );
}
