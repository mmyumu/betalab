"use client";

import { useI18n } from "@/lib/i18n";
import Link from "next/link";
import { useEffect, useMemo, useRef, useState } from "react";
import type { Experiment } from "@/types/experiment";
import {
  getExperiment,
  subscribeToExperimentStream,
  pourContents,
  openWorkbenchTool,
  closeWorkbenchTool,
} from "@/lib/api";
import { addSupply, kit, provision, supplies, vessels } from "@/lib/studio";
import { paint, occupiedVolume as volume, type Vessel } from "@/lib/glass";
import { flow, settle, sizes } from "@/lib/pouring";
import "./studio.css";

const format = (n: number) =>
  n.toLocaleString("fr-FR", { maximumFractionDigits: 3 });
const quantity = (v: Vessel, en?: boolean) =>
  [
    v.liquid > (v.suspended ?? 0) ? format(v.liquid - (v.suspended ?? 0)) + " mL" : "",
    v.suspended ? format(v.suspended) + (en ? " g suspended" : " g en suspension") : "",
    v.pellet ? format(v.pellet) + (en ? " g pellet" : " g de culot") : "",
    v.powder ? format(v.powder) + " g" : "",
  ]
    .filter(Boolean)
    .join(" + ") || (en ? "Empty" : "Vide");

type IntegratedBench = {
  experiment: Experiment;
  update: (next: Experiment) => void;
  close: () => void;
  initialSource?: string;
  initialTarget?: string;
  spatial?: boolean;
};

export function Studio({ labSession }: { labSession?: IntegratedBench } = {}) {
  const { locale } = useI18n();
  const en = labSession && locale === "en";
  const [local, setExp] = useState<Experiment>();
  const exp = labSession?.experiment ?? local;
  const first = labSession
    ? Math.max(
        0,
        vessels(labSession.experiment).findIndex(
          (v) => v.id === labSession.initialSource,
        ),
      )
    : 0;
  const [from, setFrom] = useState(first),
    [to, setTo] = useState(() => {
      const index = labSession?.initialTarget
        ? vessels(labSession.experiment).findIndex(v => v.id === labSession.initialTarget) : -1;
      return index >= 0 && index !== first ? index : first === 0 ? 1 : 0;
    });
  const [busy, setBusy] = useState(true),
    [error, setError] = useState("");
  const [message, setMessage] = useState("");
  const [journal, setJournal] = useState(false);
  const [angle, setAngle] = useState(43),
    [amount, setAmount] = useState(0);
  const [slow, setSlow] = useState(false);
  const canvas = useRef<HTMLCanvasElement>(null);
  const finish = useRef(stop);
  const motion = useRef({
    held: false,
    manual: false,
    lean: 0,
    velocity: 0,
    lastAngle: 43,
    angle: 43,
    amount: 0,
    rate: 0,
  });
  const m = motion.current;
  const items = useMemo(() => (exp ? vessels(exp, en) : kit), [exp, en]);
  const a = items[from],
    b = items[to];
  const dry = !!a && !a.liquid && !!a.powder;
  const unit = dry ? "g" : "mL";
  const limit =
    a && b
      ? Math.max(
          0,
          Math.min(
            dry ? a.powder : a.liquid,
            (b.capacity - volume(b)) / (dry ? 2 : 1),
          ),
        )
      : 0;
  const blocked =
    !a || !b
      ? en
        ? "Choose two vessels to start."
        : "Choisissez deux récipients pour commencer."
      : a.sealed || b.sealed
        ? en
          ? "Open both vessels before pouring."
          : "Ouvrez les récipients avant de verser."
        : !a.liquid && !a.powder
          ? en
            ? "Choose a filled source."
            : "Choisissez une source remplie."
          : b.kind === "jar"
            ? en
              ? "Choose a tube or vial as the destination."
              : "Choisissez un tube ou une fiole comme destination."
            : !limit
              ? en
                ? "Vessel full."
                : "Récipient plein."
              : "";
  const accept =
    labSession?.update ??
    ((next: Experiment) =>
      setExp((old) =>
        old &&
        old.id === next.id &&
        old.snapshot_version > next.snapshot_version
          ? old
          : next,
      ));
  const spatial = labSession?.spatial;
  const embedded = !!labSession;
  useEffect(() => {
    if (embedded) {
      setBusy(false);
      return;
    }
    const id = new URLSearchParams(location.search).get("lab");
    if (!id) {
      setBusy(false);
      return;
    }
    setBusy(true);
    getExperiment(id)
      .then((next) => {
        setExp(next);
        setBusy(false);
      })
      .catch((e) => {
        setError(e.message);
        setBusy(false);
        history.replaceState(null, "", "/studio");
      });
  }, [embedded]);
  const id = embedded ? undefined : exp?.id;
  useEffect(
    () =>
      id
        ? subscribeToExperimentStream(id, {
            onMessage: (next) =>
              setExp((old) =>
                old && old.snapshot_version > next.snapshot_version
                  ? old
                  : next,
              ),
          })
        : undefined,
    [id],
  );

  async function save(change: (e: Experiment) => Promise<Experiment>) {
    setBusy(true);
    setError("");
    setMessage("");
    try {
      const current = exp ?? (await provision());
      if (!exp) {
        accept(current);
        history.replaceState(null, "", "/studio?lab=" + current.id);
      }
      accept(await change(current));
    } catch (e) {
      setError(e instanceof Error ? e.message : "Connexion impossible");
    } finally {
      setBusy(false);
      m.amount = 0;
      setAmount(0);
    }
  }

  function stop(cancel = false) {
    if (!m.held && !m.manual) return;
    m.held = m.manual = false;
    m.rate = 0;
    const dose = Math.floor(m.amount * 1000) / 1000;
    if (cancel || !dose) {
      m.amount = 0;
      setAmount(0);
      return;
    }
    void save(async (current) => {
      const list = vessels(current);
      const next = await pourContents(
        current.id,
        list[from].id,
        list[to].id,
        dose,
        unit,
      );
      setMessage(
        format(dose) + " " + unit + (en ? " transferred" : " transférés"),
      );
      return next;
    });
  }

  useEffect(() => {
    finish.current = stop;
    const onBlur = () => stop();
    const key = (e: KeyboardEvent) => {
      if (e.key === "Escape") stop(true);
      if (e.code === "Space" && e.target === document.body) {
        e.preventDefault();
        if (!busy && !blocked && !e.repeat) m.held = true;
      }
    };
    const up = (e: KeyboardEvent) => {
      if (e.code === "Space") stop();
    };
    window.addEventListener("blur", onBlur);
    window.addEventListener("keydown", key);
    window.addEventListener("keyup", up);
    return () => {
      window.removeEventListener("blur", onBlur);
      window.removeEventListener("keydown", key);
      window.removeEventListener("keyup", up);
    };
  });

  useEffect(() => {
    const c = canvas.current?.getContext("2d");
    if (!c) return;
    if (!a || !b) {
      c.clearRect(0, 0, 1680, 1040);
      return;
    }
    c.setTransform(2, 0, 0, 2, 0, 0);
    let last = performance.now(),
      frame = 0;
    function tick(now: number) {
      const dt = Math.max(0, Math.min(0.05, (now - last) / 1000));
      last = now;
      if (!m.manual)
        m.angle = m.held
          ? Math.min(126, m.angle + dt * 47)
          : Math.max(43, m.angle - dt * 130);
      settle(m, m.angle - m.lastAngle, dt);
      m.lastAngle = m.angle;
      const active = (m.held || m.manual) && m.angle >= 52;
      m.rate =
        active && !blocked
          ? flow(
              a.kind,
              (volume(a) - m.amount * (dry ? 2 : 1)) / a.capacity,
              m.angle,
              dry,
            )
          : 0;
      const speed =
        (slow ? 0.17 : 1) * Math.min(dry ? 5 : 9, b.capacity * 0.24);
      if (active) {
        m.amount = Math.min(limit, m.amount + dt * m.rate * speed);
        setAmount(m.amount);
        if (m.amount >= limit || blocked) finish.current();
      }
      setAngle(Math.round(m.angle));
      const key = dry ? "powder" : "liquid";
      paint(
        c!,
        { ...a, [key]: a[key] - m.amount },
        {
          ...b,
          [key]: b[key] + m.amount,
          color: volume(b) ? b.color : a.color,
        },
        m.angle,
        m.rate,
        now / 1000,
        m.lean,
      );
      frame = requestAnimationFrame(tick);
    }
    frame = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(frame);
  }, [a, b, blocked, dry, limit, m, slow]);

  const locked = busy || m.held || m.manual;
  const hold = {
    onPointerDown: (e: React.PointerEvent) => {
      if (busy || blocked || e.button !== 0) return;
      e.currentTarget.setPointerCapture(e.pointerId);
      m.held = true;
      setMessage("");
      setError("");
    },
    onPointerMove: (e: React.PointerEvent) => {
      if (
        !m.held ||
        e.currentTarget !== canvas.current ||
        !e.currentTarget.hasPointerCapture(e.pointerId)
      )
        return;
      if (Math.abs(e.movementX) > 1 || m.manual) {
        m.manual = true;
        m.angle = Math.min(126, Math.max(43, m.angle + e.movementX * 0.42));
      }
    },
    onPointerUp: () => stop(),
    onPointerCancel: () => stop(true),
    onLostPointerCapture: () => stop(),
  };
  const lab =
    labSession?.close ??
    (() =>
      void save(async (current) => {
        location.assign("/experiments/" + current.id);
        return current;
      }));
  return (
    <div className="studio" data-spatial={spatial}>
      {spatial ? <header>
        <b>{en ? "Transfer" : "Transvasement"}</b>
        <button data-testid="return-lab" disabled={locked} onClick={lab}>
          {en ? "Back to 3D bench" : "Retour à la paillasse 3D"}　×
        </button>
      </header> : <header>
        <a
          href="/studio"
          onClick={(e) => {
            if (embedded) {
              e.preventDefault();
              if (!locked) lab();
            }
          }}
          className="brand"
        >
          <svg
            width="35"
            height="36"
            viewBox="0 0 36 36"
            fill="none"
            stroke="currentColor"
            strokeWidth="2.6"
          >
            <path d="M11 4h14M14 4v11L5 29q-1 3 3 3h20q4 0 3-3l-9-14V4M11 21q4-3 8 0t7 0" />
            <circle cx="17" cy="26" r="1" />
          </svg>
          betalab
        </a>
        <nav>
          <strong>{en ? "Workbench" : "Paillasse"}</strong>
          <button data-testid="return-lab" disabled={locked} onClick={lab}>
            {embedded ? (en ? "← Laboratory" : "← Laboratoire") : "Instruments"}
          </button>
          <Link href="/">{en ? "Experiments" : "Expériences"}</Link>
        </nav>
        <button onClick={() => setJournal(!journal)}>☷　Journal</button>
      </header>}
      <div className="desk">
        <section className="room">
          <div className="heading">
            <small>BETALAB　/　{en ? "PREPARATION" : "PRÉPARATION"}</small>
            <h1>{exp?.name ?? "Atelier de formulation"}</h1>
          </div>
          <span className="signal">
            {busy
              ? en
                ? "Syncing…"
                : "Synchronisation…"
              : exp
                ? en
                  ? "●　Saved"
                  : "●　Enregistré"
                : "●　Nouvelle expérience"}
          </span>
          <div className="shelf">
            {[64, 98, 90, 120, 67, 86, 118, 98, 78, 87].map((h, i) => (
              <i key={i} style={{ height: h }} />
            ))}
          </div>
          {(!a || !b) && (
            <div className="setup-help">
              <h2>{en ? "Prepare a transfer" : "Préparer le transfert"}</h2>
              <p>
                {en
                  ? "Add a source and an empty vessel below. Samples from your workbench appear here automatically."
                  : "Ajoutez une source et un récipient vide ci-dessous. Les échantillons de la paillasse apparaissent automatiquement ici."}
              </p>
            </div>
          )}
          <div className="scene">
            <canvas
              width="1680"
              height="1040"
              ref={canvas}
              {...hold}
              aria-label={
                en
                  ? "Hold to tilt the source"
                  : "Maintenir pour incliner la source"
              }
            />
            {a && b && angle === 43 && <div className="pour-caps">
              {[a, b].map((item, index) => {
                const { neck, h } = sizes[item.kind];
                const angleRad = 43 * Math.PI / 180;
                const x = !item.sealed ? (index ? 705 : 190) : index ? 511 : 371 - neck * Math.cos(angleRad) - 9 * Math.sin(angleRad);
                const y = !item.sealed ? 449 : index ? 456 - h + 9 : 188 - neck * Math.sin(angleRad) + 9 * Math.cos(angleRad);
                const action = item.sealed ? (en ? "Open" : "Ouvrir") : (en ? "Close" : "Fermer");
                return <button key={index} type="button" className="vessel-cap"
                  aria-label={action + " " + item.name} disabled={locked}
                  data-sealed={item.sealed}
                  style={{ left: x / 8.4 + "%", top: y / 5.2 + "%",
                    width: (item.sealed ? 2 * neck + 10 : Math.min(87, 2 * neck + 10)) / 8.4 + "%",
                    height: item.sealed ? "6.54%" : "4.5%",
                    transform: "translate(-50%, -50%) rotate(" + (item.sealed && !index ? 43 : 0) + "deg)" }}
                  onClick={() => void save(current => (item.sealed ? openWorkbenchTool : closeWorkbenchTool)(
                    current.id, { slot_id: item.slot }))} />;
              })}
            </div>}
            <div className="meter">
              <small>{en ? "TRANSFER" : "TRANSFERT"}</small>
              <b>
                {amount.toFixed(3).replace(".", en ? "." : ",")} <em>{unit}</em>
              </b>
              <small>
                {angle}°　/　{slow ? (en ? "FINE" : "FIN") : "NORMAL"}
              </small>
            </div>
          </div>
          <div className="feedback" role="status">
            {error ||
              blocked ||
              message ||
              (busy
                ? en
                  ? "Saving…"
                  : "Enregistrement…"
                : en
                  ? "Hold Space or slide right to tilt the source"
                  : "Maintenez Espace ou inclinez la source en glissant vers la droite")}
          </div>
        </section>
        <aside>
          {journal ? (
            <>
              <h2>Journal</h2>
              <button onClick={() => setJournal(false)}>
                {en ? "← Controls" : "← Commandes"}
              </button>
              {exp?.journalEntries
                .slice()
                .reverse()
                .map((entry) => <p key={entry.id}>{entry.message}</p>) ?? (
                <p>
                  {en
                    ? "No operations recorded."
                    : "Aucune manipulation enregistrée."}
                </p>
              )}
            </>
          ) : (
            <>
              <small>{en ? "WORKSTATION" : "POSTE DE TRAVAIL"}</small>
              <h2>{en ? "Transfer" : "Transvasement"}</h2>
              {[a, b].map((item, index) => (
                <div key={index} className="pick">
                  <label>
                    {index ? "Destination" : "Source"}
                    <select
                      disabled={locked}
                      value={index ? to : from}
                      onChange={(e) => {
                        const n = Number(e.target.value);
                        if (index) {
                          if (n === from) setFrom(to);
                          setTo(n);
                        } else {
                          if (n === to) setTo(from);
                          setFrom(n);
                        }
                        setMessage("");
                        setError("");
                      }}
                    >
                      {items.map((v, i) => (
                        <option key={v.id} value={i}>
                          {v.slot.replace("station_", "").padStart(2, "0")}　
                          {v.name} · {v.capacity} mL
                        </option>
                      ))}
                    </select>
                  </label>
                  {item && (
                    <div className="info">
                      <span style={{ color: item.color }}>
                        {quantity(item, en)}
                      </span>
                    </div>
                  )}
                  {!index && (
                    <button
                      className="swap"
                      disabled={locked}
                      onClick={() => {
                        setFrom(to);
                        setTo(from);
                        setMessage("");
                        setError("");
                      }}
                      aria-label={en ? "Swap" : "Inverser"}
                    >
                      ⇅
                    </button>
                  )}
                </div>
              ))}
              <div className="controls">
                <label>
                  {en ? "Tilt" : "Inclinaison"} <span>{angle}°</span>
                  <input
                    type="range"
                    min="43"
                    max="126"
                    value={angle}
                    disabled={busy || !!blocked}
                    onChange={(e) => {
                      m.manual = true;
                      m.angle = Number(e.target.value);
                      setAngle(m.angle);
                    }}
                    onPointerUp={() => stop()}
                    onPointerCancel={() => stop(true)}
                    onKeyUp={() => stop()}
                    onBlur={() => stop()}
                  />
                </label>
                <label className="fine">
                  <input
                    type="checkbox"
                    checked={slow}
                    disabled={locked}
                    onChange={(e) => setSlow(e.target.checked)}
                  />{" "}
                  {en ? "Fine flow" : "Débit de précision"}
                </label>
                <button
                  className="pour"
                  disabled={busy || !!blocked}
                  {...hold}
                  onKeyDown={(e) => {
                    if (e.key === " " || e.key === "Enter") m.held = true;
                  }}
                  onKeyUp={() => stop()}
                >
                  {en ? "Hold to pour" : "Maintenir pour verser"}
                </button>
                {!spatial && <button className="next" disabled={locked} onClick={lab}>
                  Instruments & LC-MS/MS　→
                </button>}
              </div>
            </>
          )}
        </aside>
      </div>
      <footer>
        <div className="supplies">
          <small>{en ? "ADD" : "AJOUTER"}</small>
          {(Object.keys(supplies) as Array<keyof typeof supplies>).map(
            (key) => (
              <button
                type="button"
                key={key}
                data-testid={"supply-" + key}
                disabled={locked}
                onClick={() =>
                  void save(async (current) => {
                    const { next, slot } = await addSupply(
                      current,
                      key,
                      accept,
                    );
                    const list = vessels(next);
                    const index = list.findIndex((v) => v.slot === slot);
                    const previous = list.findIndex((v) => v.slot === a?.slot);
                    if (list.length === 1) {
                      setFrom(0);
                      setTo(1);
                    } else if (list[index].liquid) {
                      const empty = list.findIndex(
                        (v, i) => i !== index && !volume(v),
                      );
                      setFrom(index);
                      setTo(empty >= 0 ? empty : previous);
                    } else {
                      setFrom(Math.max(0, previous));
                      setTo(index);
                    }
                    return next;
                  })
                }
              >
                +{" "}
                {en
                  ? {
                      water: "Ultrapure water · 32 mL",
                      solvent: "Acetonitrile · 24 mL",
                      tube: "Tube · 50 mL",
                      vial: "Vial · 2 mL",
                      jar: "Jar · 2 L",
                    }[key]
                  : supplies[key][0]}
              </button>
            ),
          )}
        </div>
        <small>
          {en ? "VESSELS" : "RÉCIPIENTS"}　/　{items.length}
        </small>
        <div>
          {items.map((item, i) => (
            <button
              disabled={locked}
              key={item.id}
              className={from === i ? "chosen" : ""}
              onClick={() => {
                if (i === to) setTo(from);
                setFrom(i);
                setError("");
                setMessage("");
              }}
            >
              <i
                className={item.kind}
                style={{
                  background: `linear-gradient(to top,${item.color} ${(100 * volume(item)) / item.capacity}%,transparent 0)`,
                }}
              />
              <span>
                {item.name}
                <small>
                  {quantity(item, en)}　·　{item.capacity} mL
                </small>
              </span>
            </button>
          ))}
        </div>
      </footer>
    </div>
  );
}
