enum HomeView {
  services,

  overview;

  static HomeView decode(String text) =>
      HomeView.values.asNameMap()[text] ?? HomeView.services;
}
