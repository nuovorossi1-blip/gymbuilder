import Toybox.Lang;
import Toybox.WatchUi;

//! GENERATO da tools/genera_caratteri_venu.py: non modificare a mano.
module FontVenuTabelle {
    const CAP_NUMERI = [100, 90, 77, 68, 58, 52, 46, 38, 34];
    const CAP_TESTO = [43, 37, 32, 28, 26, 24, 20, 18];
    const CAP_CARTELLO = [52, 46, 40, 34];
    const CAP_CONTO = 356;
    const BASE_NUMERI = [103, 93, 80, 71, 61, 55, 49, 41, 37];
    const BASE_TESTO = [61, 52, 45, 40, 37, 34, 29, 26];
    const BASE_CARTELLO = [73, 65, 57, 48];
    const BASE_CONTO = 359;
    const LATI = {"0" => [98, 98], "1" => [51, 123], "2" => [82, 82], "3" => [86, 96], "4" => [67, 42], "5" => [92, 82], "6" => [87, 92], "7" => [26, 31], "8" => [98, 98], "9" => [82, 98], ":" => [92, 90], "/" => [81, 79], "-" => [62, 62], "." => [92, 90], "," => [92, 90], "%" => [78, 78], "×" => [138, 140], "+" => [109, 109], " " => [0, 0]};

    function id(numeri as Boolean, i as Number) as Lang.ResourceId {
        if (numeri && i == 0) { return Rez.Fonts.venu_num_100; }
        if (numeri && i == 1) { return Rez.Fonts.venu_num_90; }
        if (numeri && i == 2) { return Rez.Fonts.venu_num_77; }
        if (numeri && i == 3) { return Rez.Fonts.venu_num_68; }
        if (numeri && i == 4) { return Rez.Fonts.venu_num_58; }
        if (numeri && i == 5) { return Rez.Fonts.venu_num_52; }
        if (numeri && i == 6) { return Rez.Fonts.venu_num_46; }
        if (numeri && i == 7) { return Rez.Fonts.venu_num_38; }
        if (numeri && i == 8) { return Rez.Fonts.venu_num_34; }
        if (!numeri && i == 0) { return Rez.Fonts.venu_txt_43; }
        if (!numeri && i == 1) { return Rez.Fonts.venu_txt_37; }
        if (!numeri && i == 2) { return Rez.Fonts.venu_txt_32; }
        if (!numeri && i == 3) { return Rez.Fonts.venu_txt_28; }
        if (!numeri && i == 4) { return Rez.Fonts.venu_txt_26; }
        if (!numeri && i == 5) { return Rez.Fonts.venu_txt_24; }
        if (!numeri && i == 6) { return Rez.Fonts.venu_txt_20; }
        if (!numeri && i == 7) { return Rez.Fonts.venu_txt_18; }
        return Rez.Fonts.venu_txt_18;
    }

    function idCartello(i as Number) as Lang.ResourceId {
        if (i == 0) { return Rez.Fonts.venu_cart_52; }
        if (i == 1) { return Rez.Fonts.venu_cart_46; }
        if (i == 2) { return Rez.Fonts.venu_cart_40; }
        if (i == 3) { return Rez.Fonts.venu_cart_34; }
        return Rez.Fonts.venu_cart_34;
    }
}
