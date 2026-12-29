{lib}: directory:
lib.hasPrefix "/" directory
&& directory != "/"
&& !(lib.hasInfix "//" directory)
&& !(lib.hasInfix "/../" directory)
&& !(lib.hasSuffix "/.." directory)
&& builtins.match "/[A-Za-z0-9._/-]+" directory != null
