import { useCallback, useEffect, useLayoutEffect, useRef, useState } from "react";
import type { CharacterState, Locale, PlanData, TabKey } from "./types";
import { dict, TAB_ORDER } from "./lib/i18n";
import { DEMO_CHARS } from "./lib/demo";
import { Header } from "./components/Header";
import { SyncModal } from "./components/SyncModal";
import { Views } from "./components/Views";

const STORAGE_CHARS = "chillax-web-chars-v1";
const STORAGE_ACTIVE = "chillax-web-active-v1";
const STORAGE_THEME = "chillax-web-theme-v1";
const STORAGE_LOCALE = "chillax-web-locale-v1";

function loadChars(): { chars: CharacterState[]; isDemo: boolean } {
  try {
    const raw = localStorage.getItem(STORAGE_CHARS);
    if (raw) {
      const parsed = JSON.parse(raw) as CharacterState[];
      if (Array.isArray(parsed) && parsed.length > 0) return { chars: parsed, isDemo: false };
    }
  } catch {
    // Fallback démo si stockage indisponible ou corrompu.
  }
  return { chars: DEMO_CHARS, isDemo: true };
}

export function App() {
  const [plan, setPlan] = useState<PlanData | null>(null);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [{ chars, isDemo }, setCharState] = useState(loadChars);
  const [activeKey, setActiveKey] = useState<string>(() => localStorage.getItem(STORAGE_ACTIVE) || chars[0].key);
  const [tab, setTab] = useState<TabKey>("route");
  const [locale, setLocale] = useState<Locale>(() => (localStorage.getItem(STORAGE_LOCALE) === "en" ? "en" : "fr"));
  const [theme, setTheme] = useState<"dark" | "light">(() => (localStorage.getItem(STORAGE_THEME) === "light" ? "light" : "dark"));
  const [syncOpen, setSyncOpen] = useState(false);
  const [toast, setToast] = useState<string | null>(null);
  const toastTimer = useRef<number | null>(null);

  const tabRefs = useRef<Record<string, HTMLButtonElement | null>>({});
  const [indicator, setIndicator] = useState({ left: 0, width: 0 });

  const t = dict(locale);
  const activeChar = chars.find((c) => c.key === activeKey) ?? chars[0];

  const notify = useCallback((msg: string) => {
    setToast(msg);
    if (toastTimer.current) window.clearTimeout(toastTimer.current);
    toastTimer.current = window.setTimeout(() => setToast(null), 2600);
  }, []);

  useEffect(() => {
    document.documentElement.dataset.theme = theme;
    localStorage.setItem(STORAGE_THEME, theme);
  }, [theme]);

  useEffect(() => {
    document.documentElement.dataset.class = activeChar.class;
  }, [activeChar.class]);

  useEffect(() => {
    document.documentElement.lang = locale;
    localStorage.setItem(STORAGE_LOCALE, locale);
  }, [locale]);

  useEffect(() => {
    localStorage.setItem(STORAGE_ACTIVE, activeChar.key);
  }, [activeChar.key]);

  useEffect(() => {
    fetch("./data/plan.json")
      .then((res) => {
        if (!res.ok) throw new Error(`HTTP ${res.status}`);
        return res.json();
      })
      .then((data: PlanData) => setPlan(data))
      .catch((e: unknown) => setLoadError(e instanceof Error ? e.message : String(e)));
  }, []);

  const updateIndicator = useCallback(() => {
    const el = tabRefs.current[tab];
    if (el) {
      setIndicator({ left: el.offsetLeft, width: el.offsetWidth });
    }
  }, [tab]);

  useLayoutEffect(() => {
    updateIndicator();
    window.addEventListener("resize", updateIndicator);
    return () => window.removeEventListener("resize", updateIndicator);
  }, [updateIndicator, locale, plan]);

  function persistChars(next: CharacterState[], demo = false) {
    setCharState({ chars: next, isDemo: demo });
    if (demo) localStorage.removeItem(STORAGE_CHARS);
    else localStorage.setItem(STORAGE_CHARS, JSON.stringify(next));
  }

  function mutateActive(updater: (c: CharacterState) => CharacterState) {
    const next = chars.map((c) => (c.key === activeChar.key ? updater(c) : c));
    persistChars(next, isDemo);
  }

  function handleToggleStep(stepId: string, done: boolean) {
    mutateActive((c) => ({
      ...c,
      etapes: { ...c.etapes, [stepId]: { done, at: Math.floor(Date.now() / 1000) } },
    }));
  }

  function handleChangeSpec(spe: string) {
    mutateActive((c) => ({ ...c, spe }));
    notify(locale === "en" ? `Spec switched to ${spe}` : `Spé passée en ${spe}`);
  }

  function handleToggleFast(on: boolean) {
    mutateActive((c) => ({ ...c, rapide: { ...c.rapide, on } }));
  }

  function handlePinGoal(pin: string | undefined) {
    mutateActive((c) => ({ ...c, pin }));
    notify(
      pin
        ? locale === "en" ? "Goal pinned" : "Objectif épinglé"
        : locale === "en" ? "Auto adaptive mode enabled" : "Mode adaptatif automatique réactivé"
    );
  }

  function handleToggleGuideAlways(on: boolean) {
    mutateActive((c) => ({ ...c, guideAlways: on }));
    notify(
      on
        ? locale === "en" ? "Adaptive arrow enabled in normal mode" : "Flèche adaptative activée en mode normal"
        : locale === "en" ? "Adaptive arrow limited to Ultra fast / pinned" : "Flèche limitée à Ultra fast / épinglé"
    );
  }

  function handleImportChars(imported: CharacterState[]) {
    const map = new Map(chars.map((c) => [c.key, c]));
    if (isDemo) map.clear();
    for (const item of imported) map.set(item.key, item);
    const merged = Array.from(map.values()).sort((a, b) => b.updatedAt - a.updatedAt);
    persistChars(merged, false);
    setActiveKey(imported[0].key);
  }

  function tabCount(k: TabKey): number | null {
    if (!plan) return null;
    if (k === "route") return (activeChar.rapide?.on && plan.rapide?.length ? plan.rapide.length : plan.phases.length);
    if (k === "metiers") return plan.objectifs?.length ?? 0;
    if (k === "decouvertes") return plan.decouvertes?.length ?? 0;
    if (k === "livres") return plan.livres?.livres?.length ?? 0;
    if (k === "persos") return chars.length;
    return null;
  }

  return (
    <div className="shell">
      <Header
        char={activeChar}
        allChars={chars}
        isDemo={isDemo}
        locale={locale}
        theme={theme}
        onSelectChar={setActiveKey}
        onToggleLocale={() => setLocale((l) => (l === "fr" ? "en" : "fr"))}
        onToggleTheme={() => setTheme((th) => (th === "dark" ? "light" : "dark"))}
        onOpenSync={() => setSyncOpen(true)}
      />

      <div className="tabs-wrap">
        <nav className="tabs" aria-label="Navigation">
          {TAB_ORDER.map((k) => {
            const count = tabCount(k);
            return (
              <button
                key={k}
                ref={(el) => { tabRefs.current[k] = el; }}
                type="button"
                className={`tab${tab === k ? " active" : ""}`}
                onClick={() => setTab(k)}
              >
                <span>{t.tabs[k]}</span>
                {count != null && <span className="tab-count">{count}</span>}
              </button>
            );
          })}
          <span
            className="tab-indicator"
            style={{ width: indicator.width, transform: `translateX(${indicator.left}px)` }}
          />
        </nav>
      </div>

      <main className="main">
        {loadError && (
          <div className="panel error-bar">
            {t.loadError} ({loadError})
          </div>
        )}
        {!plan && !loadError && <div className="panel">Chargement…</div>}
        {plan && (
          <div key={tab} className="view-enter">
            <Views
              tab={tab}
              plan={plan}
              char={activeChar}
              allChars={chars}
              locale={locale}
              onToggleStep={handleToggleStep}
              onSelectChar={setActiveKey}
              onChangeSpec={handleChangeSpec}
              onToggleFast={handleToggleFast}
              onPinGoal={handlePinGoal}
              onToggleGuideAlways={handleToggleGuideAlways}
            />
          </div>
        )}
      </main>

      {syncOpen && (
        <SyncModal
          activeChar={activeChar}
          locale={locale}
          onClose={() => setSyncOpen(false)}
          onImportChars={handleImportChars}
          onResetDemo={() => {
            persistChars(DEMO_CHARS, true);
            setActiveKey(DEMO_CHARS[0].key);
            setSyncOpen(false);
            notify(locale === "en" ? "Demo characters restored" : "Persos démo restaurés");
          }}
          onNotify={notify}
        />
      )}

      {toast && (
        <div className="toast" role="status" aria-live="polite">
          {toast}
        </div>
      )}
    </div>
  );
}
