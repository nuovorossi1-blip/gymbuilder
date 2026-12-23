import Toybox.Graphics;
import Toybox.Lang;

//! Sostituto vuoto di SchermiMip per i dispositivi non MIP.
module SchermiMip {
    public function disegna(dc as Dc, s as SessioneAllenamento, oraMs as Long) as Boolean {
        return false;
    }
}
