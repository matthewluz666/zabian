import { useRef, useMemo } from "react";
import { Canvas, useFrame } from "@react-three/fiber";
import { Stars, Sphere } from "@react-three/drei";
import * as THREE from "three";
import { useZabianStore } from "@/store";
import type { OrbMode } from "@/types";

// ---- Z-shaped constellation star positions ----
const CONSTELLATION_STARS: [number, number, number][] = [
  // Top row of Z
  [-1.4, 1.2, 0.1],
  [-0.7, 1.2, -0.05],
  [0, 1.2, 0.08],
  [0.7, 1.2, -0.1],
  [1.4, 1.2, 0.05],
  // Diagonal of Z
  [0.9, 0.5, 0.12],
  [0.2, 0.0, -0.08],
  [-0.5, -0.5, 0.1],
  [-1.0, -1.0, -0.05],
  // Bottom row of Z
  [-1.4, -1.2, 0.08],
  [-0.7, -1.2, -0.1],
  [0, -1.2, 0.05],
  [0.7, -1.2, -0.08],
  [1.4, -1.2, 0.1],
  // Extra ambient stars
  [0.0, 0.6, 0.3],
  [-0.9, 0.0, 0.2],
  [1.1, -0.3, -0.2],
  [-0.3, 0.9, -0.15],
  [0.5, -0.7, 0.25],
];

const LINE_CONNECTIONS: [number, number][] = [
  [0, 1],[1, 2],[2, 3],[3, 4],   // top row
  [4, 7],[7, 10],                  // diagonal
  [9, 10],[10, 11],[11, 12],[12, 13], // bottom row
  [5, 6],[6, 7],[7, 8],           // mid diagonal segments
];

const MODE_COLORS: Record<OrbMode, { core: string; accent: string; intensity: number }> = {
  idle:      { core: "#9D4EDD", accent: "#C77DFF", intensity: 1.0 },
  listening: { core: "#00F0FF", accent: "#7FFFEA", intensity: 1.6 },
  thinking:  { core: "#C77DFF", accent: "#FF9EFF", intensity: 1.3 },
  speaking:  { core: "#9D4EDD", accent: "#00F0FF", intensity: 1.8 },
  error:     { core: "#FF4466", accent: "#FF8899", intensity: 1.2 },
};

function ConstellationLine({
  start,
  end,
  opacity,
}: {
  start: THREE.Vector3;
  end: THREE.Vector3;
  opacity: number;
}) {
  const geom = useMemo(() => {
    const g = new THREE.BufferGeometry().setFromPoints([start, end]);
    return g;
  }, [start, end]);

  return (
    <line geometry={geom}>
      <lineBasicMaterial
        color="#9D4EDD"
        transparent
        opacity={opacity * 0.5}
        linewidth={1}
      />
    </line>
  );
}

function ConstellationStar({
  position,
  index,
  orbMode,
}: {
  position: [number, number, number];
  index: number;
  orbMode: OrbMode;
}) {
  const meshRef = useRef<THREE.Mesh>(null);
  const { core } = MODE_COLORS[orbMode];

  useFrame((state) => {
    if (!meshRef.current) return;
    const t = state.clock.elapsedTime;
    const phase = (index * 0.61803) * Math.PI * 2;
    meshRef.current.scale.setScalar(
      0.8 + 0.3 * Math.sin(t * 1.5 + phase)
    );
  });

  return (
    <mesh ref={meshRef} position={position}>
      <sphereGeometry args={[0.028, 8, 8]} />
      <meshBasicMaterial color={core} />
      <pointLight color={core} intensity={0.3} distance={0.8} />
    </mesh>
  );
}

function OrbCore({ orbMode, audioLevel }: { orbMode: OrbMode; audioLevel: number }) {
  const groupRef = useRef<THREE.Group>(null);
  const coreRef = useRef<THREE.Mesh>(null);
  const ringRef = useRef<THREE.Mesh>(null);
  const ring2Ref = useRef<THREE.Mesh>(null);
  const { core, accent, intensity } = MODE_COLORS[orbMode];

  const starPositions = useMemo(
    () => CONSTELLATION_STARS.map((p) => new THREE.Vector3(...p)),
    []
  );

  const lineSegments = useMemo(
    () =>
      LINE_CONNECTIONS.map(([a, b]) => ({
        start: starPositions[a],
        end: starPositions[b],
      })),
    [starPositions]
  );

  useFrame((state) => {
    const t = state.clock.elapsedTime;
    const audio = 1 + audioLevel * 0.4;

    if (groupRef.current) {
      groupRef.current.rotation.y = t * 0.08;
      groupRef.current.rotation.x = Math.sin(t * 0.15) * 0.06;
    }

    if (coreRef.current) {
      const breathe = 1 + 0.06 * Math.sin(t * 1.2) + audioLevel * 0.15;
      coreRef.current.scale.setScalar(breathe * audio * 0.8);
    }

    if (ringRef.current) {
      ringRef.current.rotation.z = t * 0.3;
      ringRef.current.rotation.x = Math.PI / 2 + Math.sin(t * 0.4) * 0.15;
    }

    if (ring2Ref.current) {
      ring2Ref.current.rotation.z = -t * 0.2;
      ring2Ref.current.rotation.y = Math.sin(t * 0.3) * 0.2;
    }
  });

  return (
    <group ref={groupRef}>
      {/* Core sphere */}
      <mesh ref={coreRef}>
        <sphereGeometry args={[0.42, 64, 64]} />
        <meshStandardMaterial
          color={core}
          emissive={core}
          emissiveIntensity={intensity * 0.8}
          roughness={0.1}
          metalness={0.9}
          transparent
          opacity={0.85}
        />
      </mesh>

      {/* Inner glow sphere */}
      <mesh scale={[1.15, 1.15, 1.15]}>
        <sphereGeometry args={[0.42, 32, 32]} />
        <meshBasicMaterial
          color={accent}
          transparent
          opacity={0.08}
          side={THREE.BackSide}
        />
      </mesh>

      {/* Outer atmosphere */}
      <mesh scale={[1.6, 1.6, 1.6]}>
        <sphereGeometry args={[0.42, 32, 32]} />
        <meshBasicMaterial
          color={core}
          transparent
          opacity={0.04}
          side={THREE.BackSide}
        />
      </mesh>

      {/* Orbital ring 1 */}
      <mesh ref={ringRef}>
        <torusGeometry args={[1.1, 0.012, 8, 128]} />
        <meshBasicMaterial color={accent} transparent opacity={0.35} />
      </mesh>

      {/* Orbital ring 2 (tilted) */}
      <mesh ref={ring2Ref} rotation={[Math.PI * 0.3, 0, 0]}>
        <torusGeometry args={[1.35, 0.007, 8, 128]} />
        <meshBasicMaterial color={core} transparent opacity={0.2} />
      </mesh>

      {/* Constellation stars */}
      <group scale={[0.9, 0.9, 0.9]}>
        {CONSTELLATION_STARS.map((pos, i) => (
          <ConstellationStar
            key={i}
            position={pos}
            index={i}
            orbMode={orbMode}
          />
        ))}

        {/* Constellation connecting lines */}
        {lineSegments.map((seg, i) => (
          <ConstellationLine
            key={i}
            start={seg.start}
            end={seg.end}
            opacity={orbMode === "idle" ? 0.5 : 1.0}
          />
        ))}
      </group>

      {/* Point lights */}
      <pointLight color={core} intensity={intensity * 2} distance={5} />
      <pointLight
        color={accent}
        intensity={intensity * 0.8}
        distance={3}
        position={[0.5, 0.5, 0.5]}
      />
    </group>
  );
}

function ParticleField({ count = 80 }: { count?: number }) {
  const posRef = useRef<THREE.Points>(null);

  const positions = useMemo(() => {
    const pos = new Float32Array(count * 3);
    for (let i = 0; i < count; i++) {
      const r = 2.2 + Math.random() * 1.5;
      const theta = Math.random() * Math.PI * 2;
      const phi = Math.acos(2 * Math.random() - 1);
      pos[i * 3] = r * Math.sin(phi) * Math.cos(theta);
      pos[i * 3 + 1] = r * Math.sin(phi) * Math.sin(theta);
      pos[i * 3 + 2] = r * Math.cos(phi);
    }
    return pos;
  }, [count]);

  useFrame((state) => {
    if (posRef.current) {
      posRef.current.rotation.y = state.clock.elapsedTime * 0.04;
      posRef.current.rotation.x = state.clock.elapsedTime * 0.02;
    }
  });

  return (
    <points ref={posRef}>
      <bufferGeometry>
        <bufferAttribute
          attach="attributes-position"
          args={[positions, 3]}
        />
      </bufferGeometry>
      <pointsMaterial
        color="#9D4EDD"
        size={0.025}
        transparent
        opacity={0.6}
        sizeAttenuation
      />
    </points>
  );
}

export default function OrbCanvas() {
  const { orbMode, audioLevel } = useZabianStore();

  return (
    <div className="w-full h-full">
      <Canvas
        camera={{ position: [0, 0, 4.5], fov: 45 }}
        gl={{ antialias: true, alpha: true }}
        style={{ background: "transparent" }}
      >
        <ambientLight intensity={0.1} />
        <Stars
          radius={30}
          depth={30}
          count={1500}
          factor={1.5}
          saturation={0.5}
          fade
        />
        <ParticleField count={100} />
        <OrbCore orbMode={orbMode} audioLevel={audioLevel} />
      </Canvas>
    </div>
  );
}
