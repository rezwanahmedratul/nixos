{
  inputs ? {},
}: final: prev:
import ../pkgs {
  inherit final prev inputs;
}
