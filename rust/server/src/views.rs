//! Cosa vede ognuno: ogni output ha i suoi temi, ma le parole sono le stesse.
//!
//! Gli output si scelgono nelle impostazioni e qui arrivano come testo JSON. Di
//! ciò che c'è scritto si guarda solo quale tema vale e cosa si vede quando non
//! si presenta nulla: com'è fatto un tema lo sa solo chi disegna.

use std::collections::HashMap;
use std::sync::Arc;

use presenter_core::{Live, Look, Slide, State};
use serde::Deserialize;
use serde_json::{Value, json};

use crate::media::is_name;
use crate::protocol::{LiveMessage, StateMessage};

/// L'output che c'è sempre. Chi non ne ha scelto un altro vede questo. Lo stesso
/// id sta in `apps/desktop`.
pub const MAIN: &str = "principale";

/// Il tema che vale finché non se ne sceglie un altro: lo stesso id sta in
/// `packages/presenter_ui`.
const USUAL_THEME: &str = "classico";

/// Ciò che vedono tutti, pronto da mandare.
pub struct Views {
    main: Arc<StateMessage>,
    outputs: HashMap<String, Arc<StateMessage>>,
    /// Per i telefoni e i tablet con dei temi scelti per loro.
    devices: HashMap<String, Arc<StateMessage>>,
}

/// Chi guarda.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Viewer {
    Output(String),
    Device { id: String, mirroring: bool },
}

impl Views {
    /// Un output che non c'è più vale come quello principale. Le scelte per un
    /// telefono contano solo mentre fa da specchio: chi comanda vede lo schermo
    /// della sala.
    pub fn of(&self, viewer: &Viewer) -> &Arc<StateMessage> {
        match viewer {
            Viewer::Output(id) => self.outputs.get(id),
            Viewer::Device { id, mirroring: true } => self.devices.get(id),
            Viewer::Device { .. } => None,
        }
        .unwrap_or(&self.main)
    }

    pub fn main(&self) -> &Arc<StateMessage> {
        &self.main
    }

    /// Vero se almeno un output ha bisogno di questo file.
    pub fn uses(&self, name: &str) -> bool {
        std::iter::once(&self.main)
            .chain(self.outputs.values())
            .chain(self.devices.values())
            .any(|view| view.media.iter().any(|n| n == name))
    }
}

#[derive(Debug, Clone, Default, Deserialize)]
#[serde(default)]
struct Output {
    id: String,
    /// Il telefono o tablet per cui valgono queste scelte.
    device: Option<String>,
    /// L'output di cui fa vedere le stesse cose.
    follow: Option<String>,
    songs: Option<String>,
    bible: Option<String>,
    /// Falso se ignora il tema e l'aspetto dei singoli canti.
    own: Option<bool>,
    /// `idle`, `free`, `black` o `transparent`.
    rest: Option<String>,
}

/// Le impostazioni lette una volta sola: si rifanno solo quando cambiano.
#[derive(Default)]
struct Looks {
    themes: Vec<Value>,
    songs: Option<String>,
    bible: Option<String>,
    idle: Option<Box<Value>>,
    used: Vec<String>,
    main: Output,
    others: Vec<Output>,
}

impl Looks {
    fn new(look: &Look) -> Self {
        let list = |text: &Option<String>| -> Vec<Value> {
            text.as_deref().and_then(|t| serde_json::from_str(t).ok()).unwrap_or_default()
        };
        let mut outputs: Vec<Output> = list(&look.outputs)
            .into_iter()
            .filter_map(|output| serde_json::from_value(output).ok())
            .collect();
        let main = outputs.iter().position(|o| o.id == MAIN).map(|i| outputs.remove(i));
        Self {
            themes: list(&look.themes).into_iter().filter(Value::is_object).collect(),
            songs: look.songs.clone(),
            bible: look.bible.clone(),
            idle: look.idle.as_deref().and_then(object),
            used: look.used.clone(),
            main: main.unwrap_or_default(),
            others: outputs,
        }
    }

    fn theme(&self, id: &str) -> Option<&Value> {
        self.themes.iter().find(|t| t["id"] == id)
    }

    /// Il tema dei canti o della Bibbia per questo output.
    fn usual(&self, output: &Output, bible: bool) -> Option<&Value> {
        let (own, main) = match bible {
            true => (&output.bible, &self.bible),
            false => (&output.songs, &self.songs),
        };
        // Un tema tolto nel frattempo vale come se non fosse stato scelto.
        own.as_deref()
            .and_then(|id| self.theme(id))
            .or_else(|| self.theme(main.as_deref().unwrap_or(USUAL_THEME)))
    }

    /// Il tema della slide a schermo: quello fatto apposta per lei o per il suo
    /// canto, poi quello del canto o della categoria, infine quello dei canti o
    /// della Bibbia.
    fn style(&self, output: &Output, live: &Live, song: &SongLook) -> Option<Box<Value>> {
        let own = output.own.unwrap_or(true);
        let made = || song.of(live.slide());
        let chosen = || live.theme.as_deref().and_then(|id| self.theme(id));
        own.then(|| made().or_else(chosen))
            .flatten()
            // Si guarda la slide e non l'`item`, che manca se il canto è stato
            // eliminato dalla libreria.
            .or_else(|| self.usual(output, live.slide().reference.is_some()))
            .cloned()
            .map(Box::new)
    }

    fn idle(&self, output: &Output) -> Option<Box<Value>> {
        let rest = |free: bool| {
            let mut idle = self.idle.clone().unwrap_or_else(|| Box::new(json!({})));
            idle["free"] = free.into();
            Some(idle)
        };
        match output.rest.as_deref() {
            Some("black") => Some(Box::new(json!({ "kind": "black" }))),
            Some("transparent") => Some(Box::new(json!({ "kind": "transparent" }))),
            Some("free") => rest(true),
            Some("idle") => rest(false),
            // Prima degli output la scelta stava nello schermo d'attesa.
            _ => self.idle.clone(),
        }
    }

    /// I file di cui ha bisogno chi disegna questo output, anche quelli che non
    /// si vedono ora.
    fn media(&self, output: &Output, idle: Option<&Value>, song: &SongLook) -> Vec<String> {
        let mut names = Vec::new();
        if let Some(idle) = idle {
            add(&mut names, &background(idle, "kind"));
        }
        let usual = [false, true].into_iter().filter_map(|bible| self.usual(output, bible));
        let own = output.own.unwrap_or(true);
        let used = self.used.iter().filter(|_| own).filter_map(|id| self.theme(id));
        let made = song.themes().filter(|_| own);
        for theme in usual.chain(used).chain(made) {
            add(&mut names, &background(theme, "background"));
            for element in theme["elements"].as_array().into_iter().flatten() {
                add(&mut names, &element["image"]);
                add(&mut names, &element["video"]);
            }
        }
        names
    }
}

/// L'aspetto fatto apposta per un canto: `{"theme":…,"slides":[{"text":…,"theme":…}]}`.
#[derive(Default)]
struct SongLook(Option<Box<Value>>);

impl SongLook {
    fn new(live: Option<&Live>) -> Self {
        Self(live.and_then(|live| live.look.as_deref()).and_then(object))
    }

    /// Una slide si riconosce dalle sue parole: non è salvata da nessuna parte, e
    /// un ritornello ripetuto resta uguale ogni volta.
    fn of(&self, slide: &Slide) -> Option<&Value> {
        let look = self.0.as_deref()?;
        let mut slides = look["slides"].as_array().into_iter().flatten();
        slides
            .find(|s| s["text"] == slide.text.as_str())
            .map(|s| &s["theme"])
            .filter(|theme| theme.is_object())
            .or_else(|| Some(&look["theme"]).filter(|theme| theme.is_object()))
    }

    fn themes(&self) -> impl Iterator<Item = &Value> {
        let look = self.0.as_deref();
        let slides = look.and_then(|l| l["slides"].as_array()).into_iter().flatten();
        look.map(|l| &l["theme"]).into_iter().chain(slides.map(|s| &s["theme"]))
    }
}

/// Lo sfondo sta in un campo che si chiama come il suo genere.
fn background(look: &Value, field: &str) -> Value {
    match look[field].as_str() {
        Some(kind @ ("image" | "video")) => look[kind].clone(),
        _ => Value::Null,
    }
}

fn add(names: &mut Vec<String>, name: &Value) {
    if let Some(name) = name.as_str()
        && is_name(name)
        && !names.iter().any(|n| n == name)
    {
        names.push(name.to_owned());
    }
}

/// Ciò che non è un oggetto JSON vale come se non ci fosse.
fn object(text: &str) -> Option<Box<Value>> {
    serde_json::from_str(text).ok().filter(Value::is_object).map(Box::new)
}

/// Prepara ciò che vede ognuno, a ogni cambio di stato.
#[derive(Default)]
pub struct Painter {
    last: Option<(Arc<Look>, Looks)>,
}

impl Painter {
    pub fn paint(&mut self, state: &State) -> Views {
        let known = self.last.take().filter(|(look, _)| *look == state.look);
        let (look, looks) = known.unwrap_or_else(|| (state.look.clone(), Looks::new(&state.look)));
        let live = state.live.as_ref();
        let song = SongLook::new(live);
        let message = live.map(LiveMessage::from);
        let view = |output: &Output| {
            let idle = looks.idle(output);
            Arc::new(StateMessage {
                rev: state.rev,
                black: state.black,
                live: message.clone(),
                style: live.and_then(|live| looks.style(output, live, &song)),
                media: looks.media(output, idle.as_deref(), &song),
                idle,
            })
        };
        let main = view(&looks.main);
        let mut outputs = HashMap::new();
        let mut devices = HashMap::new();
        for output in &looks.others {
            let Some(device) = &output.device else {
                outputs.insert(output.id.clone(), view(output));
                continue;
            };
            let followed = output.follow.as_deref().map(|id| {
                let other = looks.others.iter().find(|o| o.id == id && o.device.is_none());
                // Cosa si vede quando non si presenta nulla si sceglie a parte.
                Output { rest: output.rest.clone(), ..other.unwrap_or(&looks.main).clone() }
            });
            devices.insert(device.clone(), view(followed.as_ref().unwrap_or(output)));
        }
        self.last = Some((look, looks));
        Views { main, outputs, devices }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const THEMES: &str = r#"[{"id":"classico"},{"id":"a"},{"id":"b"},{"id":"diretta"},
        {"id":"canto","background":"image","image":"slide-1.jpg"}]"#;

    /// Un canto di due slide con i suoi temi, a schermo su questi output.
    fn state(outputs: Value, theme: Option<&str>, look: Option<Value>, index: usize) -> State {
        let slide = |text: &str| Slide { label: "Uno".into(), text: text.into(), reference: None };
        let live = Live {
            item: None,
            title: String::new(),
            subtitle: String::new(),
            slides: vec![slide("prima"), slide("seconda")].into(),
            index,
            theme: theme.map(str::to_owned),
            look: look.map(|l| l.to_string()),
        };
        let look = Look {
            themes: Some(THEMES.into()),
            songs: Some("a".into()),
            idle: Some(r#"{"kind":"stars","free":true}"#.into()),
            outputs: Some(outputs.to_string()),
            used: theme.map(str::to_owned).into_iter().collect(),
            ..Look::default()
        };
        State { live: Some(live), look: look.into(), ..State::default() }
    }

    fn id(view: &StateMessage) -> &str {
        view.style.as_ref().unwrap()["id"].as_str().unwrap()
    }

    fn output(id: &str) -> Viewer {
        Viewer::Output(id.into())
    }

    #[test]
    fn every_output_has_its_themes() {
        let outputs = json!([
            { "id": MAIN, "name": "TV 1" },
            7,
            { "id": "live", "songs": "diretta", "own": false, "rest": "transparent" },
            { "id": "tv2", "songs": "tolto", "rest": "black" },
        ]);
        let views = Painter::default().paint(&state(outputs.clone(), None, None, 0));
        assert_eq!(id(views.main()), "a");
        assert_eq!(id(views.of(&output("live"))), "diretta");
        assert_eq!(id(views.of(&output("tv2"))), "a", "il suo tema non c'è più");
        assert_eq!(id(views.of(&output("mai visto"))), "a");
        let idle = |view: &StateMessage| view.idle.clone().unwrap();
        assert_eq!(idle(views.main())["free"], true, "come prima degli output");
        assert_eq!(idle(views.of(&output("live")))["kind"], "transparent");
        assert_eq!(idle(views.of(&output("tv2")))["kind"], "black");

        // Il tema del canto vale dove non si è scelto di ignorarlo.
        let views = Painter::default().paint(&state(outputs, Some("canto"), None, 0));
        assert_eq!(id(views.main()), "canto");
        assert_eq!(views.main().media, ["slide-1.jpg"]);
        assert_eq!(id(views.of(&output("live"))), "diretta");
        assert!(views.of(&output("live")).media.is_empty());
        assert!(views.uses("slide-1.jpg") && !views.uses("slide-2.jpg"));
    }

    #[test]
    fn a_mirror_follows_an_output_or_has_its_own_themes() {
        let outputs = json!([
            { "id": "tv2", "songs": "b", "rest": "free" },
            { "id": "m1", "device": "uno", "follow": "tv2", "rest": "idle" },
            { "id": "m2", "device": "due", "songs": "diretta" },
            { "id": "m3", "device": "tre", "follow": "tolto" },
        ]);
        let views = Painter::default().paint(&state(outputs, None, None, 0));
        let look = |device: &str, mirroring| {
            id(views.of(&Viewer::Device { id: device.into(), mirroring })).to_owned()
        };
        assert_eq!(look("uno", true), "b");
        assert_eq!(look("due", true), "diretta");
        assert_eq!(look("tre", true), "a", "l'output che seguiva non c'è più");
        assert_eq!(look("nuovo", true), "a");
        assert_eq!(look("due", false), "a", "chi comanda vede lo schermo della sala");
        let first = views.of(&Viewer::Device { id: "uno".into(), mirroring: true });
        assert_eq!(first.idle.as_ref().unwrap()["free"], false);
    }

    #[test]
    fn a_song_can_have_its_own_look() {
        let look = json!({
            "theme": { "id": "suo" },
            "slides": [
                { "text": "seconda", "theme": { "id": "sola", "background": "video",
                  "video": "slide-7.mp4" } },
                { "text": "tolta", "theme": 3 },
            ],
        });
        let outputs = json!([{ "id": "live", "own": false }]);
        let mut painter = Painter::default();
        let first = painter.paint(&state(outputs.clone(), Some("b"), Some(look.clone()), 0));
        assert_eq!(id(first.main()), "suo");
        assert_eq!(first.main().media, ["slide-7.mp4"], "arriva prima che serva");
        assert_eq!(id(first.of(&output("live"))), "a");
        let second = painter.paint(&state(outputs.clone(), Some("b"), Some(look), 1));
        assert_eq!(id(second.main()), "sola");

        // Solo una slide è diversa: le altre restano con il tema del canto.
        let look = json!({ "slides": [{ "text": "seconda", "theme": { "id": "sola" } }] });
        let first = painter.paint(&state(outputs.clone(), Some("b"), Some(look), 0));
        assert_eq!(id(first.main()), "b");
        let broken = painter.paint(&state(outputs, Some("b"), Some(json!("rovinato")), 0));
        assert_eq!(id(broken.main()), "b");
    }
}
