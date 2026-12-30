# Loads the package set of the active work profile (core or declarations).
{
  workProfile,
  profileManifests,
  ...
}: {
  imports =
    (profileManifests.${workProfile} or (throw "Unknown work profile: ${workProfile}")).home;
}
