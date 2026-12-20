"use client";

import { useEffect, useLayoutEffect, useRef, useState } from "react";
import type { CuttingProgress } from "@/lib/spatial-cutting";
import type { Experiment } from "@/types/experiment";
import type { ExperimentWorkspaceWidgetId as Device } from "@/types/workbench";
import { bays, stationNames } from "@/lib/spatial-room";
import type { Vessel } from "@/lib/glass";
import type { PipetteState } from "@/types/workbench";
import { sampleStation, type Transfer } from "@/lib/spatial-sample";
import { spatialScene, type Fixture, type Hit } from "@/lib/spatial-bench";

type Props = {
  netMass?:number|null;
  experiment: Experiment;
  detail:boolean;
  computer:boolean;
  resume:()=>void;
  carried?:string;
  onTransfer:(kind:Transfer)=>void;
  onVisit:(id:Device,vessel?:string,control?:Hit["control"])=>void;
  onSelect:(key?:string)=>void;
  onRecords:(view:"book"|"results")=>void;
  items: Vessel[];
  id: string;
  busy: boolean;
  error: string;
  fr: boolean;
  pipette: PipetteState;
  onClear: () => void;
  onStock: () => void;
  onTake: (key: Exclude<Fixture, "pipette" | "inventory">) => Promise<string | undefined>;
  onPipette: (v: Vessel, volume: number) => void;
  onCap: (v: Vessel) => void;
  onPour: (source: string, target: string,amount:number,unit:"g"|"mL") => void;
  onExit: () => void;
};

function describe(hit: Hit, props: Props, equipped: boolean) {
  const { fr, pipette, items } = props;
  if(hit.meter)return hit.meter;
  if(hit.fruit && hit.accept!==false)return hit.accept?(fr?"Découper le lot":"Cut the fruit"):(fr?"Fruits à découper":"Fruit to cut");
  if(hit.accept!==undefined)return hit.accept?(fr?"Déposer ici":"Place here"):"";
  if(hit.mat && props.carried)return fr?"Poser sur le tapis":"Put down on mat";
  if(hit.transfer && !props.carried) {
    if(hit.transfer==="unseal") return fr?"Ouvrir le sachet":"Open the sample bag";
    if(hit.transfer==="unpack") return fr?"Prendre les fruits":"Take the fruit";
    if(hit.transfer==="slice") return fr?"Prendre le couteau":"Pick up the knife";
    if(hit.transfer==="grind") return fr?"Prendre les morceaux":"Take the pieces";
    if(hit.transfer==="bag") return fr?"Prendre le sachet":"Take sample bag";
    if(hit.transfer==="ticket") return fr?"Prendre l’étiquette":"Take the label";
    return fr?"Soulever le sachet":"Lift sample bag";
  }
  if(hit.control && !props.carried){
    if(hit.control==="take")return fr?"Reprendre le récipient":"Pick up vessel";
    if(hit.control==="tare")return fr?"Tarer":"Tare";
    return fr?"Démarrer le cycle":"Start cycle";
  }
  if(hit.device) return (props.carried ? (fr?"Déposer · ":"Place · "):"")+stationNames[hit.device][fr?1:0];
  if (hit.fixture) {
    const labels = {
      water: fr ? "Eau ultrapure · 32 mL" : "Ultrapure water · 32 mL",
      solvent: fr ? "Acétonitrile · 24 mL" : "Acetonitrile · 24 mL",
      jar: fr ? "Pot · 2 L" : "Jar · 2 L",
      vial: fr ? "Fiole · 2 mL" : "Vial · 2 mL",
      tube: fr ? "Tube · 50 mL" : "Tube · 50 mL",
      pipette: "P1000",
      inventory: fr ? "Inventaire" : "Inventory",
    };
    const action = hit.fixture === "inventory" ? (fr ? "Ouvrir" : "Open")
      : equipped && hit.fixture === "pipette" ? (fr ? "Reposer" : "Put down")
      : (fr ? "Prendre" : "Take");
    return action + " · " + labels[hit.fixture];
  }
  const v = items.find(v => v.id === hit.id);
  if (!v) return "";
  const content = [v.name, v.liquid ? +v.liquid.toFixed(3) + " mL" : "", v.powder ? +v.powder.toFixed(3) + " g" : ""].filter(Boolean).join(" · ");
  if (hit.lid) return (v.sealed ? (fr ? "Ouvrir" : "Open") : (fr ? "Fermer" : "Close")) + " · " + v.name;
  if(props.carried)return (fr?"Maintenir pour verser · ":"Hold to pour · ")+content;
  if (!equipped) return content+(fr?" · Clic pour porter":" · Click to carry");
  const action = v.sealed ? (fr ? "Retirer le bouchon" : "Remove cap") :
    pipette.volumeMl ? (fr ? "Distribuer" : "Dispense") : (fr ? "Aspirer" : "Aspirate");
  return action + " · " + content;
}

export default function SpatialBench(props: Props) {
  const { fr, id, items, onExit, busy, onStock, pipette } = props;
  const dialog = useRef<HTMLDialogElement>(null);
  const canvas = useRef<HTMLCanvasElement>(null);
  const tooltip = useRef<HTMLDivElement>(null);
  const scene = useRef<ReturnType<typeof spatialScene> | null>(null);
  const [unavailable, setUnavailable] = useState(false);
  const [equipped, setEquipped] = useState(false);
  const [cutting,setCutting]=useState<CuttingProgress>();
  const [holding,setHolding]=useState<Transfer>();
  const [locked,setLocked]=useState(false);
  const [message,setMessage]=useState("");
  const [bay,setBay]=useState(2);
  const [dose, setDose] = useState(200);
  const loaded = pipette.volumeMl > 0;
  const {bag,fruit}=sampleStation(props.experiment);
  const max = Math.round(pipette.capacityMl * 1000);
  const amount = loaded ? pipette.volumeMl : Math.min(max, dose) / 1000;
  const latest = useRef({ props, equipped, amount });
  useLayoutEffect(() => {
    latest.current = { props, equipped, amount };
    if(scene.current) scene.current.sync(props.items,props.experiment,props.netMass);
    scene.current?.carry(props.carried);
    scene.current?.equip(equipped, loaded);
  }, [props, equipped, amount, loaded]);
  useEffect(() => {
    const modal = dialog.current!;
    if(!latest.current.props.detail)modal.showModal();
    try {
      scene.current = spatialScene(canvas.current!, id, {
        bay:setBay,
        cutting:setCutting,
        locked:setLocked,
        busy:()=>latest.current.props.busy,
        message:value=>{setMessage(value);latest.current.props.onClear();},
        holding:setHolding,
        drop:()=>{latest.current.props.onSelect();setEquipped(false);setMessage("");latest.current.props.onClear();},
        transfer:kind=>latest.current.props.onTransfer(kind),
        station:(key,vessel,control)=>latest.current.props.onVisit(key,vessel,control),
        select:v=>{latest.current.props.onClear();latest.current.props.onSelect(v.id);},
        cap: v => latest.current.props.onCap(v),
        pour: (a,b,dose,unit) => latest.current.props.onPour(a,b,dose,unit),
        interact: async (key) => {
          const { props } = latest.current;
          if (props.busy) return;
          props.onClear();
          if (key === "inventory") { props.onStock(); }
          else if (key === "pipette") {props.onSelect(); setEquipped(value => !value);}
          else {
            const active = scene.current;
            const keyId = await props.onTake(key);
            if(keyId && active===scene.current)props.onSelect(keyId);
          }
        },
        pipette: v => {
          if (latest.current.amount > 0) latest.current.props.onPipette(v, latest.current.amount);
          else dialog.current?.querySelector("input")?.focus();
        },
        hover: (hit, x, y) => {
          const el = tooltip.current!;
          const { props, equipped } = latest.current;
          const text = describe(hit, props, equipped);
          if (el.textContent !== text) el.textContent = text;
          el.style.left = Math.max(6, Math.min(window.innerWidth - el.offsetWidth - 8, x + 16)) + "px";
          el.style.top = (y < 110 ? y + 22 : y - 53) + "px";
        },
      },fr);
      scene.current.sync(latest.current.props.items,latest.current.props.experiment,latest.current.props.netMass);
      scene.current.equip(false, !!latest.current.props.pipette.volumeMl);
      if(location.hash==="#room")scene.current.travel(0);
    } catch (reason) {
      console.error(reason);
      setUnavailable(true);
    }
    return () => {
      scene.current?.dispose();
      scene.current = null;
      modal.close();
    };
  }, [id,fr]);
  useEffect(()=>{
    const modal=dialog.current!;
    if(props.detail && !props.computer) {
      scene.current?.stopTravel();
      modal.close();
      setEquipped(false);
    } else if(!modal.open) modal.showModal();
    scene.current?.monitor(props.computer);
  },[props.detail,props.computer]);
  function drop() {
    scene.current?.clearPayload();
    setMessage("");
    props.onClear();
    props.onSelect();
    setEquipped(false);
  }
  const {measuredGrossMassG:gross,packagingTareMassG:tare}=props.experiment.limsReception;
  const massHint=gross===null?"":(fr
    ? "Net = brut − tare du sachet"
    : "Net = gross − bag tare")+" · "+gross.toFixed(1)+" − "+tare.toFixed(1)+" = "+Math.max(0,gross-tare).toFixed(1)+" g";
  const destination=holding==="bag"?(fr?"Plateau de la balance":"Weighing plate"):
    holding==="ticket"?(fr?"Sachet sur la balance":"Bag on the scale"):
    holding==="slice"?(fr?"Fruits à découper":"Fruit to cut"):
    holding==="grind"?(fr?"Broyeur":"Grinder"):(fr?"Planche de découpe":"Cutting board");
  function capture(){
    const node=canvas.current!;
    node.focus();
    const fallback=()=>setMessage(fr?"Capture indisponible · Maintiens le clic droit pour regarder.":"Mouse lock unavailable · Hold right click to look.");
    if(!node.requestPointerLock)return fallback();
    node.requestPointerLock()?.catch(fallback);
  }
  return (
    <dialog ref={dialog} className="spatial-bench" aria-busy={busy} data-cutting={!!cutting} data-locked={locked} data-computer-mode={props.computer} data-background={props.detail && !props.computer} inert={props.detail && !props.computer} aria-label={fr ? "Paillasse 3D" : "3D bench"}
      onCancel={event => {event.preventDefault(); if(props.computer)props.resume();else if(equipped || props.carried || holding || cutting)drop();else if(!locked)onExit();}}>
      <header>
        <b>betalab</b>
        <nav aria-label={fr?"Se déplacer":"Move around"}>
          {bays.map((b,i)=><button type="button" key={b.x} data-testid={"bay-"+i} aria-pressed={i===bay}
            onClick={()=>scene.current?.travel(i)}><span>{i+1}</span> {b.name[fr?1:0]}</button>)}
        </nav>
        <button type="button" disabled={!!holding} onClick={()=>props.onRecords("book")}>{fr?"Suivi":"Samples"}</button>
        <button type="button" disabled={!!holding} onClick={()=>props.onRecords("results")}>{fr?"Résultats":"Results"}</button>
        <button type="button" onClick={() => scene.current?.reset()}>{fr ? "Recentrer" : "Reset view"}</button>
        <button type="button" onClick={onExit}>{fr ? "Retour au labo" : "Back to lab"} ×</button>
      </header>
      <canvas tabIndex={-1} ref={canvas} data-testid="spatial-canvas" />
      <div className="monitor-frame" hidden={!props.computer}>
        <div className="monitor-title"><b>LIMS　 /　 {fr?"Réception":"Reception"}</b>
          <button type="button" disabled={busy} data-testid={props.computer?"return-room":undefined} onClick={props.resume}>{fr?"Quitter l’écran":"Leave screen"}　Esc</button>
        </div>
        <div id="lims-monitor" />
      </div>
      {cutting && <div className="cut-progress" data-testid="cut-progress" data-count={cutting.count} data-done={cutting.done}>
        <strong>{fr?"Découpe":"Cutting"}　{cutting.done} / {cutting.count}</strong>
        <progress value={cutting.done} max={cutting.count}/>
        <span>{fr?"Coupes centrées":"Centered cuts"}　{cutting.centered}</span>
        <span>{cutting.mass.toFixed(1)} g</span>
      </div>}
      <span className="reticle" />
      {!locked && <button className="capture" data-testid="fps" type="button" onClick={capture}>
        {fr?"Jouer en vue FPS":"Play in FPS mode"}
      </button>}
      <div className="spatial-hint" ref={tooltip} />
      {unavailable && <p role="alert">{fr ? "WebGL est indisponible. La paillasse classique reste accessible." : "WebGL unavailable. Return to the regular bench."}</p>}
      <footer>
        <button type="button" disabled={busy || unavailable || !!holding || !!props.carried || equipped} onClick={()=>{scene.current?.travel(2);onStock();}}>+ {fr ? "Inventaire" : "Inventory"}</button>
        {(props.carried || holding) && <button type="button" onClick={drop}>{fr?"Reposer":"Put down"} · {holding ? "R" : items.find(v=>v.id===props.carried)?.name}</button>}
        {equipped && <div className="spatial-dose">
          <b>P1000</b>
          {loaded ? <output>{+(amount * 1000).toFixed(2)} µL</output> :
            <label><input aria-label={fr ? "Volume en µL" : "Volume in µL"} type="number" min={1} max={max}
              value={dose || ""} disabled={busy} onBlur={() => { if (!dose) setDose(Math.min(max, 200)); }}
              onChange={event => setDose(Math.min(max, Math.max(0, Math.round(Number(event.target.value)))))} /> µL</label>}
          <button type="button" onClick={drop}>{fr ? "Reposer" : "Put down"}</button>
        </div>}
        <p role="status" data-error={!!props.error || !!message}>{props.error || message || (busy ? (fr?"Enregistrement…":"Saving…")
          : cutting ? (fr?"Maintiens le clic ou E et traverse les fruits horizontalement. Vise le centre pour obtenir deux parts égales.":"Hold click or E and sweep across the fruit horizontally. Aim through the center for two equal pieces.")
          : holding ? "→ "+destination+"　·　R "+(fr?"reposer":"return")
          : props.carried ? (fr?"Viser le tapis, un récipient ou un appareil · R reposer":"Aim at mat, vessel or device · R to return")
          : equipped ? (fr?"Viser un récipient ouvert · R reposer":"Aim at an open vessel · R to return")
          : bay===0 ? props.experiment.limsReception.printedLabelTicket ?
            (fr?"Étiquette prête sur l’imprimante":"Label ready at printer")
            : props.experiment.workspace.widgets.find(w=>w.id==="gross_balance")?.tool ?
              props.experiment.limsReception.status==="received" ? (fr?"Porte le sachet à la découpe":"Carry bag to cutting board")
              : massHint+(fr?" · Enregistre sur le LIMS":" · Register on the LIMS")
            : (fr?"Prends un sachet dans le bac":"Take a bag from the tote")
          : bay===1 && fruit ? (fruit.materialState==="cut" ? (fr?"Garde tous les morceaux ensemble pour conserver la masse du lot.":"Keep all pieces together to preserve the lot mass.") : (fr?"Utilise le couteau":"Use the knife"))
          : bay===1 && bag ? (fr?"Prépare les fruits":"Prepare fruit") : bays[bay].name[fr?1:0])}</p>
        <small>{cutting?(fr?"R · Reposer le couteau":"R · Put knife down"):fr?"ZQSD · Souris · E ou clic · Échap":"WASD · Mouse · E or click · Esc"}</small>
      </footer>
    </dialog>
  );
}
