import Toybox.Lang;
import Toybox.WatchUi;

//! GENERATO da tools/genera_tela_mip.py: non modificare a mano.
module FontMipTabelle {
    const CAP_NUM = [84, 72, 66, 62, 53, 48, 45, 41, 36, 34, 28];
    const CAP_TESTO = [40, 30, 28, 26, 24, 22, 20, 17, 15];
    const CAP_ETIC = [20, 19, 17, 15, 13];
    const CAP_CART = [50, 44, 38, 32];
    const CAP_CONTO = 325;
    const CAP_CUORI = [33, 27, 22, 16];
    const CAP_FIAMME = [35, 31];

    const PX_NUM_260 = [48, 41, 38, 36, 30, 27, 26, 23, 21, 19, 16];
    const BASE_NUM_260 = [51, 44, 41, 39, 33, 30, 29, 26, 24, 22, 19];
    const PX_TESTO_260 = [23, 17, 16, 15, 14, 13, 11, 10, 9];
    const BASE_TESTO_260 = [33, 24, 23, 22, 20, 19, 16, 15, 13];
    const PX_ETIC_260 = [11, 11, 10, 9, 9];
    const BASE_ETIC_260 = [16, 16, 15, 13, 13];
    const PX_CART_260 = [29, 25, 22, 18];
    const BASE_CART_260 = [41, 36, 31, 26];
    const PX_CONTO_260 = 186;
    const BASE_CONTO_260 = 189;
    const PX_CUORI_260 = [19, 15, 13, 9];
    const PX_FIAMME_260 = [20, 18];

    const PX_NUM_218 = [40, 35, 32, 30, 25, 23, 22, 20, 17, 16, 13];
    const BASE_NUM_218 = [43, 38, 35, 33, 28, 26, 25, 23, 20, 19, 16];
    const PX_TESTO_218 = [19, 14, 13, 12, 12, 11, 10, 8, 7];
    const BASE_TESTO_218 = [27, 20, 19, 17, 17, 16, 15, 12, 10];
    const PX_ETIC_218 = [10, 9, 9, 9, 9];
    const BASE_ETIC_218 = [15, 13, 13, 13, 13];
    const PX_CART_218 = [24, 21, 18, 15];
    const BASE_CART_218 = [34, 30, 26, 22];
    const PX_CONTO_218 = 156;
    const BASE_CONTO_218 = 159;
    const PX_CUORI_218 = [16, 13, 11, 8];
    const PX_FIAMME_218 = [17, 15];

    const LATI = {"0" => [98, 98], "1" => [51, 123], "2" => [82, 82], "3" => [86, 96], "4" => [67, 42], "5" => [92, 82], "6" => [87, 92], "7" => [26, 31], "8" => [98, 98], "9" => [82, 98], ":" => [92, 90], "/" => [81, 79], "-" => [62, 62], "." => [92, 90], "," => [92, 90], "%" => [78, 78], "×" => [138, 140], "+" => [109, 109], " " => [0, 0]};

    function idNum(i as Number) as Lang.ResourceId {
        if (i == 0) { return Rez.Fonts.tela_num_84; }
        if (i == 1) { return Rez.Fonts.tela_num_72; }
        if (i == 2) { return Rez.Fonts.tela_num_66; }
        if (i == 3) { return Rez.Fonts.tela_num_62; }
        if (i == 4) { return Rez.Fonts.tela_num_53; }
        if (i == 5) { return Rez.Fonts.tela_num_48; }
        if (i == 6) { return Rez.Fonts.tela_num_45; }
        if (i == 7) { return Rez.Fonts.tela_num_41; }
        if (i == 8) { return Rez.Fonts.tela_num_36; }
        if (i == 9) { return Rez.Fonts.tela_num_34; }
        if (i == 10) { return Rez.Fonts.tela_num_28; }
        return Rez.Fonts.tela_num_28;
    }

    function idTesto(i as Number) as Lang.ResourceId {
        if (i == 0) { return Rez.Fonts.tela_txt_40; }
        if (i == 1) { return Rez.Fonts.tela_txt_30; }
        if (i == 2) { return Rez.Fonts.tela_txt_28; }
        if (i == 3) { return Rez.Fonts.tela_txt_26; }
        if (i == 4) { return Rez.Fonts.tela_txt_24; }
        if (i == 5) { return Rez.Fonts.tela_txt_22; }
        if (i == 6) { return Rez.Fonts.tela_txt_20; }
        if (i == 7) { return Rez.Fonts.tela_txt_17; }
        if (i == 8) { return Rez.Fonts.tela_txt_15; }
        return Rez.Fonts.tela_txt_15;
    }

    function idEtic(i as Number) as Lang.ResourceId {
        if (i == 0) { return Rez.Fonts.tela_etic_20; }
        if (i == 1) { return Rez.Fonts.tela_etic_19; }
        if (i == 2) { return Rez.Fonts.tela_etic_17; }
        if (i == 3) { return Rez.Fonts.tela_etic_15; }
        if (i == 4) { return Rez.Fonts.tela_etic_13; }
        return Rez.Fonts.tela_etic_13;
    }

    function idCart(i as Number) as Lang.ResourceId {
        if (i == 0) { return Rez.Fonts.tela_cart_50; }
        if (i == 1) { return Rez.Fonts.tela_cart_44; }
        if (i == 2) { return Rez.Fonts.tela_cart_38; }
        if (i == 3) { return Rez.Fonts.tela_cart_32; }
        return Rez.Fonts.tela_cart_32;
    }

    function idCuore(i as Number) as Lang.ResourceId {
        if (i == 0) { return Rez.Drawables.tela_cuore_33; }
        if (i == 1) { return Rez.Drawables.tela_cuore_27; }
        if (i == 2) { return Rez.Drawables.tela_cuore_22; }
        if (i == 3) { return Rez.Drawables.tela_cuore_16; }
        return Rez.Drawables.tela_cuore_16;
    }

    function idFiamma(i as Number) as Lang.ResourceId {
        if (i == 0) { return Rez.Drawables.tela_fiamma_35; }
        if (i == 1) { return Rez.Drawables.tela_fiamma_31; }
        return Rez.Drawables.tela_fiamma_31;
    }
}
