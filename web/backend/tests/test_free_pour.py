from fastapi.testclient import TestClient

from app.main import app


def test_free_pour_conserves_material_and_rejects_overflow():
    with TestClient(app) as client:
        base = "/experiments/" + client.post("/experiments", json={}).json()["id"]
        for i, tool in enumerate(["hdpe_storage_jar_2l", "centrifuge_tube_50ml"], 1):
            client.post(f"{base}/workbench/slots/station_{i}/place-tool", json={"tool_id": tool})
        snapshot = client.post(
            base + "/debug/produce-presets/apple_powder_residual_co2/spawn-on-workbench",
            json={"target_slot_id": "station_1", "total_mass_g": 100, "residual_co2_mass_g": 0},
        ).json()
        a, b = [slot["tool"]["id"] for slot in snapshot["workbench"]["slots"]]
        body = {"source_id": a, "target_id": b, "amount": 30, "unit": "g"}
        assert client.post(base + "/pour", json=body).status_code == 400
        result = client.post(base + "/pour", json={**body, "amount": 5}).json()
        assert [s["tool"]["produce_fractions"][0]["mass_g"] for s in result["workbench"]["slots"]] == [95, 5]


def test_free_pour_liquid_is_atomic():
    with TestClient(app) as client:
        base = "/experiments/" + client.post("/experiments").json()["id"]
        for i in [1, 2]:
            result = client.post(f"{base}/workbench/slots/station_{i}/place-tool", json={"tool_id": "centrifuge_tube_50ml"})
        a, b = [slot["tool"]["id"] for slot in result.json()["workbench"]["slots"]]
        client.post(f"{base}/workbench/tools/{a}/liquids", json={"liquid_id": "acetonitrile_extraction", "volume_ml": 10})
        body = {"source_id": a, "target_id": b, "amount": 4, "unit": "mL"}
        assert client.post(base + "/pour", json={**body, "amount": 11}).status_code == 400
        result = client.post(base + "/pour", json=body).json()
        assert [s["tool"]["liquids"][0]["volume_ml"] for s in result["workbench"]["slots"]] == [6, 4]
        assert result["pipette"]["volume_ml"] == 0


def test_vial_pour_checks_seals_capacity_and_source_identity():
    with TestClient(app) as client:
        base = "/experiments/" + client.post("/experiments").json()["id"]
        for i, tool in enumerate(["centrifuge_tube_50ml", "sample_vial_lcms"], 1):
            result = client.post(f"{base}/workbench/slots/station_{i}/place-tool", json={"tool_id": tool})
        a, b = [slot["tool"]["id"] for slot in result.json()["workbench"]["slots"]]
        client.post(f"{base}/workbench/tools/{a}/liquids", json={"liquid_id": "ultrapure_water_rinse", "volume_ml": 5})
        body = {"source_id": a, "target_id": b, "amount": 1.125, "unit": "mL"}
        for override in [{"target_id": a}, {"amount": 2.001}, {"unit": "g"}]:
            assert client.post(base + "/pour", json={**body, **override}).status_code == 400
        assert client.post(f"{base}/workbench/tools/{b}/close").is_success
        assert client.post(base + "/pour", json=body).status_code == 400
        assert client.post(f"{base}/workbench/tools/{b}/open").is_success
        result = client.post(base + "/pour", json=body).json()
        assert [s["tool"]["liquids"][0]["volume_ml"] for s in result["workbench"]["slots"]] == [3.875, 1.125]
