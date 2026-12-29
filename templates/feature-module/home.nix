{
  lib,
  hostMetadata,
  ...
}: {
  config = lib.mkIf hostMetadata.features.exampleFeature {
    home.sessionVariables.EXAMPLE_FEATURE_ENABLED = "1";
  };
}
