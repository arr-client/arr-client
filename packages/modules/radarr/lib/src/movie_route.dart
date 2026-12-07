library;

const movieIdParameter = 'movieId';

const movieDetailPattern = 'radarr/movies/:$movieIdParameter';

String movieDetailPath(int id) => 'radarr/movies/$id';

const collectionsPath = 'radarr/collections';
