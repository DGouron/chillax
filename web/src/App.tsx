import { useEffect, useState } from "react";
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

  const t = dict(locale);
  const activeChar = chars.find((c) => c.key === activeKey) ?? chars[0];

  useEffect(() => {
    document.documentElement.dataset.theme = theme;
    localStorage.setItem(STORAGE_THEME, theme);
  }, [theme]);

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
  }

  function handleToggleFast(on: boolean) {
    mutateActive((c) => ({ ...c, rapide: { ...c.rapide, on } }));
  }

  function handleImportChars(imported: CharacterState[]) {
    const map = new Map(chars.map((c) => [c.key, c]));
    if (isDemo) map.clear();
    for (const item of imported) map.set(item.key, item);
    const merged = Array.from(map.values()).sort((a, b) => b.updatedAt - a.updatedAt);
    persistChars(merged, false);
    setActiveKey(imported[0].key);
  }

  return (
    <div className="shell">
      <Header
        char={activeChar}
        isDemo={isDemo}
        locale={locale}
        theme={theme}
        onToggleLocale={() => setLocale((l) => (l === "fr" ? "en" : "fr"))}
        onToggleTheme={() => setTheme((th) => (th === "dark" ? "light" : "dark"))}
        onOpenSync={() => setSyncOpen(true)}
      />

      <nav className="tabs" aria-label="Navigation">
        {TAB_ORDER.map((k) => (
          <button
            key={k}
            type="button"
            className={`tab${tab === k ? " active" : ""}`}
            onClick={() => setTab(k)}
          >
            {t.tabs[k]}
          </button>
        ))}
      </nav>

      <main className="main">
        {loadError && (
          <div className="panel error-bar">
            {t.loadError} ({loadError})
          </div>
        )}
        {!plan && !loadError && <div className="panel">Chargement…</div>}
        {plan && (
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
          />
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
          }}
        />
      )}
    </div>
  );
}
