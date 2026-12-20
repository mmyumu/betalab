"use client";
import {
  createContext,
  useContext,
  useCallback,
  useEffect,
  useRef,
  useState,
  type ReactNode,
} from "react";
import { useI18n } from "@/lib/i18n";
import { paintStandingVessel, type Vessel } from "@/lib/glass";
import { addSupply, supplies, vessels } from "@/lib/studio";
import { addWorkbenchSlot, startGrinderCycle, startVortexCycle, startCentrifugeCycle, tareAnalyticalBalance, pourContents, addWorkspaceWidget, moveObject, aspiratePipette, dispensePipette, closeWorkbenchTool, openWorkbenchTool, placeWorkbenchToolInRackSlot } from "@/lib/api";
import { labObjectives } from "@/lib/lab-objectives";
import { equipmentSpace } from "@/lib/equipment-space";
import { roomFrames } from "@/lib/room";
import type { Experiment } from "@/types/experiment";
import type { AddWorkspaceWidgetPayload } from "@/types/api-payloads";
import type {
  RackSlot,
  BenchToolInstance,
  ExperimentWorkspaceWidgetId as Device,
} from "@/types/workbench";
import { LcMsMsRunResults } from "./lcmsms-run-results";
import { PreparationReport } from "./preparation-report";
import { Studio } from "./studio";
import { GlassChoice } from "./glass-choice";
import dynamic from "next/dynamic";
import "./laboratory.css";
import "./bench-light.css";
import "./spatial-room.css";
import { manipulateSample, type Transfer } from "@/lib/spatial-sample";
import { StationContext } from "./station-context";
import { pairedDevices, stationNames } from "@/lib/spatial-room";

const SpatialBench = dynamic(() => import("./spatial-bench"), { ssr: false });

export type LabSession = {
  update: (exp: Experiment) => void;
  addWidget: (payload: AddWorkspaceWidgetPayload) => Promise<void>;
};

const stages = [
  {
    id: "intake",
    label: ["Reception", "Réception"],
    devices: ["basket", "lims", "gross_balance"],
  },
  {
    id: "prep",
    label: ["Preparation", "Préparation"],
    devices: ["workbench", "grinder", "analytical_balance"],
  },
  {
    id: "extraction",
    label: ["Extraction", "Extraction"],
    devices: ["ice_bath", "vortex", "centrifuge"],
  },
  {
    id: "analysis",
    label: ["LC-MS/MS", "LC-MS/MS"],
    devices: ["rack", "instrument"],
  },
] as const;

const PourContext = createContext<{
  items: Vessel[];
  open: (id: string, target?: string) => void;
  stock: (slot: string) => void;
  locked: boolean;
} | null>(null);

export function useBenchGestures() {
  return useContext(PourContext);
}

function Stockroom({ close, choose, busy, error }: {
  close: () => void;
  choose: (key: keyof typeof supplies) => void;
  busy: boolean;
  error: string;
}) {
  const { locale } = useI18n();
  const fr = locale === "fr";
  const ref = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    const node = ref.current!;
    node.showModal();
    return () => node.close();
  }, []);
  return (
    <dialog className="bench-stockroom" ref={ref} aria-label={fr ? "Inventaire" : "Inventory"}
      onCancel={event => { event.preventDefault(); if (!busy) close(); }}
      onClick={event => { if (!busy && event.target === event.currentTarget) close(); }}>
      <section>
        <header><h2>{fr ? "Inventaire" : "Inventory"}</h2>
          <button type="button" disabled={busy} onClick={close} aria-label={fr ? "Retour" : "Back"}>×</button>
        </header>
        <div className="stock-shelf">
          {(["tube", "vial", "jar"] as const).map(kind =>
            <GlassChoice key={kind} kind={kind} label={kind === "jar" ? (fr ? "Pot" : "Jar") : kind === "vial" ? (fr ? "Fiole" : "Vial") : "Tube"}
              capacity={kind === "tube" ? 50 : kind === "jar" ? 2000 : 2}
              disabled={busy} onClick={() => choose(kind)} />)}
        </div>
        <h3>{fr ? "Solutions en tube" : "Prepared tubes"}</h3>
        <div className="stock-solutions">
          {(["water", "solvent"] as const).map(key =>
            <button type="button" key={key} data-testid={"stock-" + key} disabled={busy} onClick={() => choose(key)}>
              <i aria-hidden />{fr ? supplies[key][0] : key === "water" ? "Ultrapure water · 32 mL" : "Acetonitrile · 24 mL"}
            </button>)}
        </div>
        {error && <p role="alert">{error}</p>}
      </section>
    </dialog>
  );
}

export function VesselPreview({
  tool,
  segments,
  children,
}: {
  tool: BenchToolInstance | null;
  segments: number;
  children: ReactNode;
}) {
  const item = useContext(PourContext)?.items.find((v) => v.id === tool?.id);
  const ref = useRef<HTMLCanvasElement>(null);
  useEffect(() => {
    if (!item || !window.CanvasRenderingContext2D) return;
    const c = ref.current?.getContext("2d");
    if (c) paintStandingVessel(c, item);
  }, [item]);
  if (!item || !tool) return <>{children}</>;
  return (
    <canvas
      aria-hidden="true"
      ref={ref}
      width={180}
      height={260}
      className="lab-glass"
      data-kind={tool.toolType}
      data-tone="neutral"
      data-fill-segments={segments}
      data-seal-state={item.sealed ? "sealed" : "open"}
      data-primary-produce-cut-state={
        tool.produceLots?.[0]?.materialState ?? ""
      }
      data-produce-lot-count={tool.produceLots?.length ?? 0}
      data-powder-mass-g={item.powder}
    />
  );
}

function TransferDialog({ children }: { children: ReactNode }) {
  const ref = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    const dialog = ref.current!;
    dialog.showModal();
    const previous = document.body.style.overflow;
    document.body.style.overflow = "hidden";
    return () => {
      dialog.close();
      document.body.style.overflow = previous;
    };
  }, []);
  return (
    <dialog
      ref={ref}
      aria-label="Transvasement"
      className="transfer-view"
      onCancel={(e) => e.preventDefault()}
    >
      {children}
    </dialog>
  );
}

function reveal(id: Device) {
  const element = document.querySelector<HTMLElement>(
    '[data-testid="widget-' + id + '"]',
  );
  if (!element) return;
  const viewport = element.closest(".lab-world");
  if (viewport && id === "gross_balance") {
    // Keep the basket and the weighing plate together in the viewport.
    viewport.scrollTo({
      top: Math.max(0, element.offsetTop - viewport.clientHeight / 2),
      left: Math.max(
        0,
        element.offsetLeft + element.offsetWidth + 18 - viewport.clientWidth,
      ),
    });
  } else {
    element.scrollIntoView({
      block:
        element.offsetHeight > (viewport?.clientHeight ?? 0)
          ? "start"
          : "center",
      inline: "nearest",
      behavior: "smooth",
    });
  }
  element.animate?.(
    [{ outline: "4px solid #00c8ac" }, { outline: "4px solid transparent" }],
    { duration: 2100 },
  );
}



export function Laboratory({
  netMass,
  onDrawer,
  session,
  experiment: e,
  busy,
  skip,
  load,
  seal,
  children,
}: {
  netMass?:number|null;
  onDrawer?: (id?:Device)=>void;
  load: () => void;
  seal: (s: RackSlot, v: BenchToolInstance) => void;
  session?: LabSession;
  experiment: Experiment;
  busy: boolean;
  skip: () => void;
  children: ReactNode;
}) {
  const { locale } = useI18n();
  const fr = locale === "fr",
    lang = fr ? 1 : 0;

  const [stage, setStage] = useState<number>(0);
  const [panel, setPanel] = useState<"lab" | "book" | "results">("lab");
  const [three, setThree] = useState(false);
  const [station,setStation]=useState<Device>();
  const [carried,setCarried]=useState<string>();
  const carrying=carried ? e.workbench.slots.find(s=>s.tool?.id===carried)?.tool : null;
  const detail=three && (!!station || panel!=="lab");
  const resume=useCallback(()=>{
    onDrawer?.();
    setStation(undefined);
    setPanel("lab");
    setError("");
  },[onDrawer]);
  useEffect(()=>{
    if(!detail) return;
    const escape=(event:KeyboardEvent)=>{
      if(event.key==="Escape" && !event.defaultPrevented && !document.querySelector("dialog:modal") &&
        !(event.target instanceof HTMLInputElement)) resume();
    };
    window.addEventListener("keydown",escape);
    return ()=>window.removeEventListener("keydown",escape);
  },[detail,resume]);
  useEffect(()=>{
    if (!station) return;
    const surface=document.querySelector<HTMLElement>(".lab-world");
    surface?.scrollTo(0,0);
  },[station]);
  const [night, setNight] = useState(false);
  const [stock, setStock] = useState<string | null>(null);
  const [target, setTarget] = useState<string>();
  const [source, setSource] = useState<string | null>(null);
  const [pending, setPending] = useState(false);
  const [error, setError] = useState("");
  const [selectedRun, setSelectedRun] = useState("");
  const [focus, setFocus] = useState<Device>();
  useEffect(() => {
    try { setNight(localStorage.getItem("betalab.light") === "night"); } catch {}
    if (["#room","#3d"].includes(location.hash)) setThree(true);
    if (location.hash === "#pour") {
      setSource("");
      history.replaceState(
        history.state,
        "",
        location.pathname + location.search,
      );
    }
  }, []);
  const widgets = e.workspace.widgets;
  const device = (id: Device) => widgets.find((w) => w.id === id);
  const runs = device("instrument")?.sequenceRuns ?? [];
  const run = runs.find((r) => r.id === selectedRun) ?? runs.at(-1);
  const current = runs.at(-1);
  const active = current && current.elapsedS < current.totalDurationS;
  const containers = vessels(e, !fr);
  const rack = e.rack.slots;
  const occupied = rack.filter((s) => s.tool);
  const next = rack.find((s) => !s.tool);
  const onBench = containers.map((v) => v.id);
  useEffect(() => {
    if (!focus || !widgets.some((w) => w.id === focus && w.isPresent)) return;
    const frame = requestAnimationFrame(() => {
      reveal(focus);
      setFocus(undefined);
    });
    return () => cancelAnimationFrame(frame);
  }, [widgets, focus]);
  if (!session) return <>{children}</>;
  const locked = busy || pending;
  const open = (id: string, destination?: string) => {
    if (locked || !onBench.includes(id) || (destination && !onBench.includes(destination))) return;
    setTarget(destination);
    setSource(id);
  };
  const take = async (key: keyof typeof supplies) => {
    if (locked) return;
    setPending(true);
    setError("");
    try {
      const { next, slot } = await addSupply(e, key, session.update, stock || undefined);
      session.update(next);
      setStock(null);
      return next.workbench.slots.find(s => s.id === slot)?.tool?.id;
    } catch (reason) {
      setError(reason instanceof Error ? reason.message : String(reason));
    } finally { setPending(false); }
  };
  const pipetteTransfer = async (v: Vessel, volume: number) => {
    if (locked) return;
    if (v.sealed || (!e.pipette.volumeMl && !v.liquid)) {
      setError(v.sealed ? (fr ? "Retire le bouchon." : "Remove the cap.")
        : (fr ? "Ce récipient ne contient pas de liquide." : "This vessel contains no liquid."));
      return;
    }
    setPending(true);
    setError("");
    try {
      const transfer = e.pipette.volumeMl ? dispensePipette : aspiratePipette;
      session.update(await transfer(e.id, { tool_id: v.id, delta_volume_ml: volume }));
    } catch (reason) {
      setError(reason instanceof Error ? reason.message : String(reason));
    } finally { setPending(false); }
  };
  const pourInRoom = async (from:string,to:string,dose:number,unit:"g"|"mL")=>{
    if(locked)return;
    setPending(true);
    setError("");
    try {session.update(await pourContents(e.id,from,to,dose,unit));}
    catch(reason){setError(reason instanceof Error?reason.message:String(reason));}
    finally{setPending(false);}
  };
  const toggleCap = async (v: Vessel) => {
    if (locked) return;
    setPending(true);
    setError("");
    try {
      session.update(await (v.sealed ? openWorkbenchTool : closeWorkbenchTool)(e.id, { slot_id: v.slot }));
    } catch (reason) {
      setError(reason instanceof Error ? reason.message : String(reason));
    } finally { setPending(false); }
  };
  const locate = async (id: Device) => {
    setPanel("lab");
    if (device(id)?.isPresent) {
      setFocus(id);
      return;
    }
    const surface = document.querySelector<HTMLElement>(
      '[data-testid="widget-workspace"]',
    );
    const basket = surface?.querySelector<HTMLElement>(
      '[data-object="basket"]',
    );
    const frame = roomFrames[id];
    const position = equipmentSpace(
      surface,
      frame.width,
      frame.fallbackHeight,
      {
        x:
          id === "gross_balance" && basket
            ? basket.offsetLeft
            : Math.round(((surface?.clientWidth ?? 1180) - frame.width) / 2),
        y: (surface?.parentElement?.scrollTop ?? 0) + 350,
      },
    );
    await session.addWidget({
      widget_id: id,
      anchor: "top-left",
      offset_x: position.x,
      offset_y: position.y,
    });
    setFocus(id);
  };
  async function visit(id:Device,vesselId?:string,transfer?:Transfer,control?:"take"|"start"|"tare") {
    if(!session || locked) return;
    setError("");
    setPending(true);
    try {
      let current=e;
      const source=vesselId && e.workbench.slots.find(s=>s.tool?.id===vesselId);
      const required=source || transfer || control ? [id] : pairedDevices(id);
      for(const key of required) {
        const widget=current.workspace.widgets.find(w=>w.id===key);
        if(!widget || widget.isPresent) continue;
        if(widget.isTrashed) {
          if(key!==id) continue;
          throw new Error(fr?"Récupère cet appareil dans la poubelle.":"Recover this device from waste first.");
        }
        const frame=roomFrames[key];
        const surface=document.querySelector<HTMLElement>('[data-testid="widget-workspace"]');
        const position=equipmentSpace(surface,frame.width,frame.fallbackHeight,{x:330,y:350});
        current=await addWorkspaceWidget(current.id,{widget_id:key,anchor:"top-left",offset_x:position.x,offset_y:position.y});
        session.update(current);
      }
      if(control==="start" || control==="tare"){
        if(id==="grinder")current=await startGrinderCycle(current.id,{widget_id:"grinder"});
        if(id==="vortex")current=await startVortexCycle(current.id);
        if(id==="centrifuge")current=await startCentrifugeCycle(current.id);
        if(id==="analytical_balance")current=await tareAnalyticalBalance(current.id);
        session.update(current);
        return;
      }
      if(control==="take" && (id==="vortex" || id==="ice_bath" || id==="centrifuge" || id==="analytical_balance")){
        const tool=current.workspace.widgets.find(w=>w.id===id)?.tool;
        if(!tool)return;
        const free=()=>current.workbench.slots.find(s=>!s.tool && !s.surfaceProduceLots?.length);
        if(!free()){
          current=await addWorkbenchSlot(current.id);
          session.update(current);
        }
        const slot=free();
        if(!slot)throw new Error(fr?"Libère un poste.":"Clear a station.");
        current=await moveObject(current.id,{entity:{kind:"tool",id:tool.id},source:{kind:id,id},
          destination:{kind:"workbench_slot",id:slot.id}});
        session.update(current);
        setCarried(tool.id);
        return;
      }
      if(transfer) {
        session.update(await manipulateSample(current,transfer,session.update,fr));
        return;
      }
      if(source && source.tool) {
        if(id==="rack") {
          if(!next || current.rack.state!=="available") throw new Error(fr?"Portoir indisponible.":"Rack unavailable.");
          current=await placeWorkbenchToolInRackSlot(current.id,{source_slot_id:source.id,rack_slot_id:next.id});
        } else if(id==="trash" || id==="ice_bath" || id==="vortex" || id==="centrifuge" || id==="analytical_balance" || id==="gross_balance") {
          const kind=id==="trash"?"trash_bin":id;
          current=await moveObject(current.id,{
            entity:{kind:"tool",id:source.tool.id},source:{kind:"workbench",id:source.id},
            destination:{kind,id:kind}
          });
        } else {
          throw new Error(fr?"Repose le récipient pour utiliser ce poste.":"Put the vessel down to use this station.");
        }
        session.update(current);
        setCarried(undefined);
        return;
      }
      setPanel("lab");
      onDrawer?.(id);
      setStation(id);
      setStage(id==="workbench" || id==="trash" ? 1 : Math.max(0,stages.findIndex(s=>s.devices.some(key=>key===id))));
    } catch (reason) {
      setError(reason instanceof Error?reason.message:String(reason));
    } finally {setPending(false);}
  }
  const toRack = async (slot: string) => {
    if (!next || locked) return;
    setPending(true);
    setError("");
    try {
      session.update(
        await placeWorkbenchToolInRackSlot(e.id, {
          source_slot_id: slot,
          rack_slot_id: next.id,
        }),
      );
    } catch (err) {
      setError(String(err));
    } finally {
      setPending(false);
    }
  };
  return (
    <>
      <section
        className="workflow"
        data-light={night && !detail ? "night" : "day"}
        data-inspect={detail ? station ?? "records" : undefined}
        data-view={panel}

        data-stage={stages[stage].id}
      >
        {detail && (station!=="lims" || panel!=="lab") && <div className="station-bar">
          <button type="button" onClick={resume} data-testid="return-room">← {fr?"Retour en 3D":"Back to 3D"}</button>
          {station && pairedDevices(station).map(key=><button type="button" key={key} aria-pressed={station===key && panel==="lab"} disabled={locked}
            onClick={()=>void visit(key)}>{stationNames[key][lang]}</button>)}
          <button type="button" onClick={()=>setPanel("book")}>{fr?"Échantillons":"Samples"}</button>
          <button type="button" onClick={()=>setPanel("results")}>{fr?"Résultats":"Results"} ({runs.length})</button>
        </div>}
        <nav>
          {stages.map((s, i) => (
            <button
              type="button"
              key={s.id}
              data-testid={"stage-" + s.id}
              aria-pressed={stage === i && panel === "lab"}
              onClick={() => {
                setPanel("lab");
                setStage(i);
              }}
            >
              <span>0{i + 1}</span>
              {s.label[lang]}
            </button>
          ))}
          <button
            type="button"
            data-testid="stage-results"
            aria-pressed={panel === "results"}
            onClick={() => setPanel("results")}
          >
            <span>05</span>
            {fr ? "Résultats" : "Results"} ({runs.length})
          </button>
          <button
            type="button"
            data-testid="open-notebook"
            aria-pressed={panel === "book"}
            onClick={() => setPanel(panel === "book" ? "lab" : "book")}
          >
            {fr ? "Échantillons" : "Samples"}
          </button>
          <button
            type="button"
            data-testid="layout-mode"
            onClick={() => {
              setPanel("lab");
              setFocus("workbench");
            }}
          >
            {fr ? "Paillasse" : "Bench"}
            <svg aria-hidden className="ml-2 inline-block" width="14" height="14" viewBox="0 0 16 16" fill="none" stroke="currentColor">
              <circle cx="8" cy="8" r="5" />
              <path d="M8 0v5m0 6v5M0 8h5m6 0h5" />
            </svg>
          </button>
          <button type="button" className="light-toggle" aria-pressed={night}
            title={fr ? "Éclairage" : "Lighting"} onClick={() => {
              setNight(!night);
              try { localStorage.setItem("betalab.light", night ? "day" : "night"); } catch {}
            }}>{night ? (fr ? "☀ Jour" : "☀ Day") : (fr ? "☾ Nuit" : "☾ Night")}</button>
          <button type="button" className="spatial-toggle" data-testid="spatial" onClick={() => {resume(); setThree(true);}}>
            {fr ? "Paillasse 3D" : "3D bench"}
          </button>
        </nav>
        {active && (
          <progress
            aria-label="LC-MS/MS"
            value={current.elapsedS}
            max={current.totalDurationS}
          />
        )}
        {panel === "lab" ? (
          <div className="instruments">
            <p data-testid="current-objective" aria-live="polite">
              <span>◎ {fr ? "OBJECTIF" : "OBJECTIVE"}</span>
              {labObjectives(e, fr)[stage]()}
            </p>
            {stages[stage].devices.map((id) => {
              const w = device(id);
              return (
                <button
                  key={id}
                  type="button"
                  data-testid={"locate-" + id}
                  disabled={locked || !w || w.isTrashed}
                  onClick={() => void locate(id)}
                >
                  <span>{w?.isTrashed ? "×" : w?.isPresent ? "↘" : "+"}</span>{" "}
                  {w?.label ?? id}
                </button>
              );
            })}
          </div>
        ) : (
          <div className="lab-records">
            <button
              type="button"
              className="back"
              onClick={() => detail && !station ? resume() : setPanel("lab")}
            >
              ← {fr ? "Laboratoire" : "Laboratory"}
            </button>
            {panel === "book" ? (
              <>
                <h2>{fr ? "Suivi des échantillons" : "Sample tracking"}</h2>
                {e.limsEntries.map((entry) => (
                  <p key={entry.id}>
                    {entry.labSampleCode} · {entry.orchardName} ·{" "}
                    {entry.harvestDate} · {entry.measuredSampleMassG ?? "—"} g
                  </p>
                ))}
                <PreparationReport experiment={e} fr={fr} />
                <div className="rack-overview">
                  <b>Rack</b>
                  <span data-testid="rack-count">
                    {occupied.length} / {rack.length}
                  </span>
                  {rack.map((s, i) => (
                    <span
                      className={s.tool ? "filled" : ""}
                      title={s.tool?.fieldLabelText || s.tool?.label || s.label}
                      key={s.id}
                    >
                      {i + 1}
                    </span>
                  ))}
                </div>
                {error && <p role="alert">{error}</p>}
                {containers.length === 0 && (
                  <p>
                    {fr
                      ? "Prenez un récipient dans l’inventaire d’un poste vide."
                      : "Choose a vessel from an empty station’s inventory."}
                  </p>
                )}
                {containers.map((v) => (
                  <div key={v.id} className="sample-line">
                    <span>
                      {e.workbench.slots.find((s) => s.id === v.slot)?.label}
                    </span>
                    <b>
                      {v.name} · {v.capacity} mL
                    </b>
                    <span>
                      {Number(v.liquid.toFixed(3))} mL　
                      {Number((v.powder + (v.pellet ?? 0) + (v.suspended ?? 0)).toFixed(3))} g
                    </span>
                    <button disabled={locked} onClick={() => open(v.id)}>
                      {fr ? "Transvaser" : "Transfer"} ↗
                    </button>
                    {v.kind === "vial" &&
                      next &&
                      device("rack")?.isPresent &&
                      e.rack.state === "available" && (
                        <button
                          data-testid="rack-vial"
                          disabled={locked}
                          onClick={() => void toRack(v.slot)}
                        >
                          → {next.label}
                        </button>
                      )}
                  </div>
                ))}
                {occupied.map((s) => (
                  <div className="sample-line" key={s.id}>
                    <span>{s.label}</span>
                    <b>{s.tool?.fieldLabelText || s.tool?.label}</b>
                    <span>
                      {s.tool?.isSealed
                        ? fr
                          ? "Fermée"
                          : "Sealed"
                        : fr
                          ? "Ouverte"
                          : "Open"}
                    </span>
                    {s.tool &&
                      !s.tool.isSealed &&
                      e.rack.state === "available" && (
                        <button
                          data-testid="seal-rack-vial"
                          disabled={locked}
                          onClick={() => seal(s, s.tool!)}
                        >
                          {fr ? "Fermer" : "Seal"}
                        </button>
                      )}
                  </div>
                ))}
                {occupied.length > 0 &&
                  device("instrument")?.isPresent &&
                  device("rack")?.isPresent &&
                  e.rack.state === "available" && (
                    <button
                      data-testid="load-rack"
                      disabled={
                        locked || occupied.some((s) => !s.tool?.isSealed)
                      }
                      onClick={() => {
                        load();
                        setStage(3);
                        setPanel("lab");
                        if(three) setStation("instrument");
                        else setFocus("instrument");
                      }}
                    >
                      {fr ? "Charger le rack" : "Load rack"} → LC-MS/MS
                    </button>
                  )}
              </>
            ) : (
              <>
                <h2>{fr ? "Acquisitions" : "Acquisitions"} · LC-MS/MS</h2>
                {run ? (
                  <>
                    <select
                      aria-label="Acquisition"
                      value={run.id}
                      onChange={(event) => setSelectedRun(event.target.value)}
                    >
                      {runs.map((r, i) => (
                        <option key={r.id} value={r.id}>
                          {i + 1} · {r.methodId} · {r.injections.length}{" "}
                          injection(s)
                        </option>
                      ))}
                    </select>
                    <LcMsMsRunResults
                      key={run.id}
                      experimentId={e.id}
                      runs={[run]}
                      isCommandPending={busy}
                      onSkip={run === current ? skip : undefined}
                    />
                  </>
                ) : (
                  <button
                    onClick={() => {
                      if(three) void visit("instrument");
                      else setPanel("lab");
                      setStage(3);
                    }}
                  >
                    {fr
                      ? "Préparer la première séquence"
                      : "Prepare the first sequence"}{" "}
                    →
                  </button>
                )}
              </>
            )}
          </div>
        )}
      </section>
      <PourContext.Provider value={{ items: containers, open, locked, stock: slot => { setError(""); setStock(slot); } }}>
        <StationContext.Provider value={detail && station ? pairedDevices(station) : null}>{children}</StationContext.Provider>
      </PourContext.Provider>
      {three && <SpatialBench netMass={netMass} onTransfer={kind=>void visit(kind==="grind"?"grinder": ["bag","weighed","ticket"].includes(kind)?"gross_balance":"workbench",undefined,kind)} experiment={e} detail={detail} carried={carrying?.id}
        onSelect={setCarried} onVisit={(id,vessel,control)=>visit(id,vessel,undefined,control)} onRecords={setPanel}
        pipette={e.pipette} onPipette={pipetteTransfer}
        onTake={take} onClear={() => setError("")} items={containers} id={e.id} fr={fr} busy={locked} error={error}
        onStock={() => { setError(""); setStock(""); }} onCap={toggleCap} onPour={pourInRoom} computer={station==="lims" && panel==="lab"} resume={resume}
        onExit={() => { resume();setCarried(undefined);setThree(false); if (["#room","#3d"].includes(location.hash)) history.replaceState(null, "", location.pathname + location.search); }} />}
      {stock !== null && <Stockroom close={() => setStock(null)} choose={take} busy={locked} error={error} />}
      {source !== null && (
        <TransferDialog>
          <Studio
            labSession={{
              experiment: e,
              update: session.update,
              close: () => setSource(null),
              initialSource: source,
              initialTarget: target,
              spatial: three,
            }}
          />
        </TransferDialog>
      )}
    </>
  );
}
