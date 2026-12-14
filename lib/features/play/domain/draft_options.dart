/// What a draft offers its drafters, as the host chose: the packs held
/// looked back on, what came round shown, everyone's pool looked over,
/// the packs moving on together, a pick taken back.
class DraftOptions {
  const DraftOptions({
    this.history = true,
    this.wheel = true,
    this.overview = true,
    this.synchronous = true,
    this.undo = true,
  });

  final bool history;
  final bool wheel;
  final bool overview;
  final bool synchronous;
  final bool undo;
}
