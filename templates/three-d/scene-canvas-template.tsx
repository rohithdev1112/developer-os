'use client';

import { Canvas } from '@react-three/fiber';
import {
  Component,
  Suspense,
  useCallback,
  useEffect,
  useState,
  type ErrorInfo,
  type ReactNode,
} from 'react';
import * as THREE from 'three';

interface CanvasErrorBoundaryProps {
  readonly fallback: ReactNode;
  readonly children: ReactNode;
}

interface CanvasErrorBoundaryState {
  readonly hasError: boolean;
}

class CanvasErrorBoundary extends Component<CanvasErrorBoundaryProps, CanvasErrorBoundaryState> {
  public override state: CanvasErrorBoundaryState = { hasError: false };

  public static getDerivedStateFromError(): CanvasErrorBoundaryState {
    return { hasError: true };
  }

  public override componentDidCatch(_error: Error, _info: ErrorInfo): void {
    // Wire to Sentry / structured telemetry in consuming app.
  }

  public override render(): ReactNode {
    return this.state.hasError ? this.props.fallback : this.props.children;
  }
}

function isWebGLAvailable(): boolean {
  if (typeof document === 'undefined') {
    return true;
  }
  try {
    const canvas = document.createElement('canvas');
    return Boolean(canvas.getContext('webgl2') ?? canvas.getContext('webgl'));
  } catch {
    return false;
  }
}

function usePrefersReducedMotion(): boolean {
  const [reduced, setReduced] = useState(false);

  useEffect(() => {
    const query = window.matchMedia('(prefers-reduced-motion: reduce)');
    setReduced(query.matches);
    const handler = (event: MediaQueryListEvent) => setReduced(event.matches);
    query.addEventListener('change', handler);
    return () => query.removeEventListener('change', handler);
  }, []);

  return reduced;
}

export interface SceneCanvasProps {
  readonly children: ReactNode;
  readonly fallback: ReactNode;
  readonly className?: string | undefined;
  readonly ariaLabel?: string | undefined;
  readonly frameloop?: 'always' | 'demand' | undefined;
}

/**
 * Production React Three Fiber Canvas wrapper:
 * - Capped DPR `[1, 2]` to protect mobile GPUs and battery
 * - ErrorBoundary + WebGL availability detection + context-loss fallback
 * - Respects `prefers-reduced-motion` (switches to on-demand rendering)
 * - Clean renderer disposal on unmount
 */
export function SceneCanvas({
  children,
  fallback,
  className = 'h-full w-full',
  ariaLabel = 'Interactive 3D scene',
  frameloop = 'demand',
}: SceneCanvasProps): ReactNode {
  const [webglReady, setWebglReady] = useState(true);
  const [contextLost, setContextLost] = useState(false);
  const prefersReducedMotion = usePrefersReducedMotion();

  useEffect(() => {
    setWebglReady(isWebGLAvailable());
  }, []);

  const handleCreated = useCallback(
    ({ gl }: { gl: THREE.WebGLRenderer }) => {
      const domElement = gl.domElement;

      const onLost = (event: Event) => {
        event.preventDefault();
        setContextLost(true);
      };
      const onRestored = () => {
        setContextLost(false);
      };

      domElement.addEventListener('webglcontextlost', onLost, false);
      domElement.addEventListener('webglcontextrestored', onRestored, false);

      return () => {
        domElement.removeEventListener('webglcontextlost', onLost);
        domElement.removeEventListener('webglcontextrestored', onRestored);
        gl.dispose();
      };
    },
    [],
  );

  if (!webglReady || contextLost) {
    return fallback;
  }

  const effectiveFrameloop = prefersReducedMotion ? 'demand' : frameloop;

  return (
    <CanvasErrorBoundary fallback={fallback}>
      <div role="img" aria-label={ariaLabel} className={className}>
        <Canvas
          dpr={[1, 2]}
          frameloop={effectiveFrameloop}
          shadows="percentage"
          camera={{ position: [0, 2, 6], fov: 45, near: 0.1, far: 100 }}
          gl={{
            antialias: true,
            powerPreference: 'high-performance',
            toneMapping: THREE.ACESFilmicToneMapping,
            toneMappingExposure: 1,
            outputColorSpace: THREE.SRGBColorSpace,
          }}
          onCreated={handleCreated}
        >
          <Suspense fallback={null}>{children}</Suspense>
        </Canvas>
      </div>
    </CanvasErrorBoundary>
  );
}
