//! Elenca le reti di questo PC, la migliore per prima.

fn main() {
    for network in presenter_server::networks() {
        println!("{network:?}");
    }
}
