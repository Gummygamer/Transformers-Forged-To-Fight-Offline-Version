// Compiled as part of the host test binary against the operator's assemblies.
use super::*;

#[test]
fn awake_and_start() {
    let mut state = State::default();
    let mut nodes = [Node::default()];
    state
        .run(program("Setup", 0).unwrap(), &[], 5, 0, &mut nodes)
        .unwrap();
    assert_eq!(
        state.fields[&(None, "Setup Setup::<Instance>k__BackingField")]
            .clone()
            .object(),
        Some(5)
    );
    assert_eq!(
        state.fields[&(None, "System.String Setup::_apiEndPoint")]
            .clone()
            .text()
            .as_deref(),
        Some("http://127.0.0.1:8080")
    );
    assert_eq!(
        state.fields[&(
            Some(5),
            "System.Boolean Setup::<LoadMainSceneOnLogin>k__BackingField"
        )]
            .clone()
            .int(),
        Some(1)
    );
    assert_eq!(state.timers, ["Total_Load_Time", "boot"]);
    assert!(state.log.contains("Model: Nintendo Switch 2"));

    let code = program("Setup", 3).unwrap();
    assert!(state.run(code, &[], 5, 0, &mut nodes).is_none());
    let kept = |name: &str| {
        state
            .preserved
            .iter()
            .any(|id| state.dynamic.get(id).is_some_and(|n| n == name))
    };
    assert!(
        kept("WebViewCallbacks"),
        "{:?}",
        state
            .preserved
            .iter()
            .map(|id| state.dynamic.get(id))
            .collect::<Vec<_>>()
    );
    let hub = state.fields[&(None, "EB.Sparx.Hub EB.Sparx.Hub::<Instance>k__BackingField")]
        .clone()
        .object()
        .unwrap();
    let go = state.owners[&hub];
    assert_eq!(state.dynamic[&go], "sparxhub");
    assert!(state.preserved.contains(&go));
    assert_eq!(state.cultures, [true; 3]);
    assert_eq!(state.certificates.len(), 6);
    assert!(state
        .certificates
        .iter()
        .all(|bytes| bytes.starts_with(&[0x30, 0x82])));
    let config = state.fields[&(
        Some(hub),
        "EB.Sparx.Config EB.Sparx.Hub::<Config>k__BackingField",
    )]
        .clone()
        .object()
        .unwrap();
    let field = |key| state.fields[&(Some(config), key)].clone();
    assert_eq!(
        field("System.String EB.Sparx.Config::ApiEndpoint")
            .text()
            .as_deref(),
        Some("http://127.0.0.1:8080")
    );
    assert_eq!(
        field("System.Int32 EB.Sparx.Config::ApiKeepAlive").int(),
        Some(45)
    );
    assert_eq!(field("EB.Language EB.Sparx.Config::Locale").int(), Some(1));
    assert_eq!(
        field("System.Boolean EB.Sparx.Config::LoadLocalizer").int(),
        Some(0)
    );
    let list =
        field("System.Collections.Generic.List`1<System.Type> EB.Sparx.Config::GameComponents")
            .object()
            .unwrap();
    let components = state.lists[&list]
        .iter()
        .map(|v| match v {
            Value::Type(t) => *t,
            _ => panic!("expected component type"),
        })
        .collect::<Vec<_>>();
    assert_eq!(components.len(), 11);
    assert!(components.contains(&"Quests.QuestsManager"));
    assert!(state
        .networks
        .values()
        .any(|v| *v == "EB.Sparx.NetworkENet"));
    assert_eq!(
        state.report_url.as_deref(),
        Some("http://127.0.0.1:8080/bugs")
    );
    let ep = state.fields[&(
        Some(hub),
        "EB.Sparx.EndPoint EB.Sparx.Hub::<ApiEndPoint>k__BackingField",
    )]
        .clone()
        .object()
        .unwrap();
    assert_eq!(state.class(ep), Some("EB.Sparx.HttpEndPoint"));
    assert_eq!(
        state.fields[&(
            Some(ep),
            "System.String EB.Sparx.EndPoint::<Url>k__BackingField"
        )]
            .clone()
            .text()
            .as_deref(),
        Some("http://127.0.0.1:8080")
    );
    let opts = state.fields[&(
        Some(ep),
        "EB.Sparx.EndPointOptions EB.Sparx.EndPoint::<Options>k__BackingField",
    )]
        .clone()
        .object()
        .unwrap();
    assert_eq!(
        state.fields[&(
            Some(opts),
            "System.Int32 EB.Sparx.EndPointOptions::KeepAliveInterval"
        )]
            .clone()
            .int(),
        Some(45)
    );
    assert_eq!(state.signers.len(), 1);
    assert_eq!(state.subscriptions[&(Some(hub), "Update")].len(), 1);
    assert_eq!(state.subscriptions[&(None, "MemoryBreach")].len(), 1);
    let managed_list = |field| {
        let id = state.fields[&(Some(hub), field)].clone().object().unwrap();
        state.lists[&id]
            .iter()
            .map(|v| state.class(v.clone().object().unwrap()).unwrap())
            .collect::<Vec<_>>()
    };
    let managers =
        managed_list("System.Collections.Generic.List`1<EB.Sparx.Manager> EB.Sparx.Hub::_managers");
    assert_eq!(managers.len(), 34, "{managers:?}");
    assert_eq!(managers.last(), Some(&"EB.Sparx.PrizesManager"));
    assert!(managed_list(
        "System.Collections.Generic.List`1<EB.Sparx.Updatable> EB.Sparx.Hub::_update"
    )
    .contains(&"EB.Sparx.AutoRefreshingController"));
    assert!(managed_list(
        "System.Collections.Generic.List`1<EB.Sparx.SubSystem> EB.Sparx.Hub::_subsystems"
    )
    .contains(&"EB.Sparx.LoginManager"));
    let archive = state.archive.as_ref().unwrap();
    assert_eq!(archive.verify(), Some(2603));
    let (_, icon) = archive.load("PORTRAITS/HeroTile_BGRarity1.png").unwrap();
    assert!(icon.starts_with(b"\x89PNG"));
    assert!(archive.load("../missing").is_none());
    assert_eq!(state.sleep_timeout, -1);
    assert_eq!(
        state.fields[&(None, "EB.Language Setup::Locale")]
            .clone()
            .int(),
        Some(1)
    );
    assert_eq!(
        state.blocked,
        Some("WebSocket.add_OnMessage IL_0017 EB.Action`1<System.String> EB.Net.WebSocket::OnMessage")
    );
}

#[test]
fn malformed_audio_cue_is_rejected() {
    let mut state = State::default();
    let mut nodes = [Node::default()];
    let code = program("AudioCatalogueComponent", 0).unwrap();
    assert!(state.run(code, &[255; 36], 3, 0, &mut nodes).is_none());
    assert!(state.registry.is_empty());
}

#[test]
fn driver_registration() {
    let mut state = State::default();
    state.run(INITIALIZERS, &[], 0, 0, &mut []).unwrap();
    let manager = state.fields[&(
        None,
        "EB.FileSystem.Manager EB.FileSystem.Manager::<Instance>k__BackingField",
    )]
        .clone()
        .object()
        .unwrap();
    let id = |field| {
        state.fields[&(Some(manager), field)]
            .clone()
            .object()
            .unwrap()
    };
    let drivers=&state.maps[&id("System.Collections.Generic.Dictionary`2<System.String,EB.FileSystem.Driver> EB.FileSystem.Manager::_drivers")];
    assert_eq!(drivers.len(), 5);
    assert!(drivers.contains_key("http"));
    let search = &state.lists
        [&id("System.Collections.Generic.List`1<System.String> EB.FileSystem.Manager::_search")];
    assert_eq!(
        search
            .iter()
            .map(|s| s.clone().text().unwrap())
            .collect::<Vec<_>>(),
        ["odr", "pack", "zip", "file"]
    );
}
