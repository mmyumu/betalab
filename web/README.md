# Betalab Web

Run the commands below from `web/`. The standalone Godot game is documented in [game/README.md](../game/README.md).

Betalab is a web-based simulation prototype focused on LC-MS/MS chromatography.

The goal of V1 is to let a user:

- prepare `Std 1`, `Std 2` and `Sample` flasks
- transfer those preparations into vials
- place the vials in an autosampler rack
- run a sequence of simulated runs
- visualize simplified results by transitions

## Architecture

The project is deliberately split into two applications.

- `frontend/`: user interface built with `Next.js`
- `backend/`: simulation engine and API built with `FastAPI`

This separation makes it possible to:

- keep the business logic in a Python backend
- change the interface without throwing away the engine
- prepare for richer data exports down the line

## Repo Status

The repo currently contains:

- a `FastAPI` skeleton with an in-memory experiment engine
- a `Next.js` skeleton with a first static GUI based on the expected state
- product and architecture documentation

It is not yet an application you can run without installing the dependencies.

## Development Approach

The project now follows a TDD approach for new features:

- write the test first
- implement afterwards
- verify through unit tests as you go

Code written before this decision is progressively covered by characterization tests in `backend/tests/`.

## Documents

Documents to read first:

- [CHROMATO_V1_DIRECTION.md](./docs/CHROMATO_V1_DIRECTION.md)
- [CHROMATO_GUI_CONCEPT.md](./docs/CHROMATO_GUI_CONCEPT.md)

The [LAB_SIMULATION_BLUEPRINT.md](./docs/LAB_SIMULATION_BLUEPRINT.md) document is still useful as a starting point, but it is no longer the project's main framing.

## Backend

The backend exposes a simple experiment-oriented API:

- `POST /experiments`
- `GET /experiments/{experiment_id}`
- `POST /experiments/{experiment_id}/commands`

The business commands planned for V1 are:

- `create_flask`
- `add_liquid`
- `transfer_to_vial`
- `place_vial_in_rack`
- `run_sequence`

## Frontend

The frontend is designed as a lab workbench GUI:

- preparation bench
- flasks and vials
- autosampler rack
- results panel

### 3D laboratory

Select **Enter the 3D lab** to start at reception. For an existing
experiment, append `#room` to start at reception or `#3d` to start at
the bench. Select **Play in FPS mode** to capture the mouse. Look around
while walking with WASD, ZQSD or arrows. Hold Shift to run. Aim with the
center dot and click or press E. R returns the held item. Escape releases
the mouse for menus and numeric input. Without capture, hold the right
mouse button to look around or click objects directly. Scroll to zoom.
Keys 1–5 jump to the five work areas around the U-shaped counter.

1. Pick up the sample bag and place it on the gross balance. Read the
   weight on the device. Use the LIMS monitor to register the sample,
   then print a label. Leave the screen, take the ticket from the printer
   and apply it to the bag. Carry the bag to the cutting board.
2. Open the bag, take the fruit and put it on the board. Pick up the
   knife, hold click or E, then sweep horizontally across each fruit.
   A single stroke can cut several apples. Aim for the centers to make
   similar halves. R puts the knife down. Partial cuts are remembered
   in this browser. The server records the cut when the batch is complete.
   Carry all the pieces to the grinder. The red switch starts a cycle.
   Use the green button on the analytical balance to tare.
3. Pick up water from the H₂O stock and put it on the mat. Repeat with
   a vial from the rack. Click a cap to seal or open a vessel. Take
   the open tube, aim at the open vial and hold click or E to tilt.
   Release to stop. For a metered transfer pick up the pipette, set
   the volume in µL, select the source, then the receiving vessel.
   Cabinets and drawers open **Inventory**. Use the waste bin to discard
   a vessel or inspect its contents when empty-handed.
4. Place tubes in the ice bath, vortex or centrifuge. Use the vortex
   dial or centrifuge switch to start a cycle. Take a tube out by
   selecting it. Click the housing for detailed instrument controls.
5. Stage vials in the autosampler rack. Open the analysis workstation
   to load the rack, launch acquisition, and inspect and export results.

The WebGL view and station controls share the same experiment. Vessel
positions are local to the browser. The server stores contents and seal
states. **Back to 3D** leaves a workstation. **Back to lab** opens the
classic workspace. The guided tutorial uses that workspace.

## Planned Startup

Once the dependencies are installed:

### Backend

```bash
cd backend
uv sync
uv run uvicorn app.main:app --reload
```

Backend tests:

```bash
cd backend
uv run pytest
```

### Frontend

```bash
cd frontend
pnpm install
pnpm dev
```

Frontend dev notes:

- `pnpm dev` is the reference server for both the local frontend and the E2E tests.
- The local server uses `.next-dev`, the E2E tests use `.next-e2e`, and the production build uses `.next`. This isolation prevents a build or an E2E test from corrupting the live-reload cache.
- The E2E tests always reuse a server already available on their local port.
- To reset all Next.js caches in exceptional cases: `pnpm clean:next`.

## Next Steps

1. Wire the frontend to the backend API
2. Make the business commands interactive
3. Enrich the simulation of transitions and chromatograms
4. Introduce matrix and solvent scenarios
