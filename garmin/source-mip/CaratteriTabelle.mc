import Toybox.Lang;
import Toybox.WatchUi;

//! GENERATO da tools/genera_caratteri_mip.py: non modificare a mano.
module CaratteriTabelle {
    // [livello 0..4][slot 0..8]; slot: 0 XTINY,1 TINY,2 SMALL,3 MEDIUM,4 LARGE,5 NUMBER_MILD,6 NUMBER_MEDIUM,7 NUMBER_HOT,8 NUMBER_THAI_HOT
    const ASC_260 = [[21, 32, 35, 42, 45, 50, 59, 99, 113], [18, 28, 30, 36, 38, 43, 50, 85, 97], [15, 23, 25, 30, 32, 36, 42, 71, 81], [13, 20, 21, 26, 27, 31, 36, 60, 69], [11, 17, 19, 23, 24, 27, 32, 53, 61]];
    const H_260 = [[27, 41, 45, 52, 56, 63, 74, 125, 143], [23, 35, 38, 44, 48, 54, 64, 107, 122], [19, 29, 32, 37, 40, 45, 53, 89, 102], [16, 25, 27, 31, 34, 38, 45, 76, 87], [14, 22, 24, 28, 30, 34, 40, 67, 77]];
    const CIFRE_260 = [[14, 24, 27, 31, 34, 38, 43, 59, 62], [12, 20, 23, 26, 29, 32, 37, 50, 53], [10, 17, 19, 22, 24, 27, 31, 42, 44], [9, 14, 16, 19, 20, 23, 26, 36, 37], [8, 13, 14, 17, 18, 20, 23, 32, 33]];   // sc(nuova, f)
    const ASC_218 = [[21, 25, 29, 35, 35, 45, 59, 83, 97], [18, 22, 25, 30, 30, 38, 50, 71, 83], [15, 18, 21, 25, 25, 32, 42, 59, 69], [13, 15, 18, 21, 21, 27, 36, 50, 59], [11, 14, 16, 19, 19, 24, 32, 44, 52]];
    const H_218 = [[27, 32, 36, 45, 45, 56, 74, 104, 120], [23, 28, 31, 38, 38, 48, 64, 89, 103], [19, 23, 26, 32, 32, 40, 53, 74, 86], [16, 20, 22, 27, 27, 34, 45, 63, 73], [14, 17, 20, 24, 24, 30, 40, 56, 65]];
    const CIFRE_218 = [[13, 20, 22, 27, 27, 34, 36, 49, 50], [11, 17, 19, 23, 23, 29, 31, 42, 43], [9, 14, 16, 19, 19, 24, 26, 35, 36], [8, 12, 14, 16, 16, 20, 22, 30, 31], [7, 11, 12, 14, 14, 18, 20, 26, 27]];

    function id(livello as Number, slot as Number) as Lang.ResourceId {
        var p = livello * 9 + slot;
        if (p == 0) { return Rez.Fonts.mip_xtiny_l1; }
        if (p == 1) { return Rez.Fonts.mip_tiny_l1; }
        if (p == 2) { return Rez.Fonts.mip_small_l1; }
        if (p == 3) { return Rez.Fonts.mip_medium_l1; }
        if (p == 4) { return Rez.Fonts.mip_large_l1; }
        if (p == 5) { return Rez.Fonts.mip_num_mild_l1; }
        if (p == 6) { return Rez.Fonts.mip_num_medium_l1; }
        if (p == 7) { return Rez.Fonts.mip_num_hot_l1; }
        if (p == 8) { return Rez.Fonts.mip_num_thai_l1; }
        if (p == 9) { return Rez.Fonts.mip_xtiny_l3; }
        if (p == 10) { return Rez.Fonts.mip_tiny_l3; }
        if (p == 11) { return Rez.Fonts.mip_small_l3; }
        if (p == 12) { return Rez.Fonts.mip_medium_l3; }
        if (p == 13) { return Rez.Fonts.mip_large_l3; }
        if (p == 14) { return Rez.Fonts.mip_num_mild_l3; }
        if (p == 15) { return Rez.Fonts.mip_num_medium_l3; }
        if (p == 16) { return Rez.Fonts.mip_num_hot_l3; }
        if (p == 17) { return Rez.Fonts.mip_num_thai_l3; }
        if (p == 18) { return Rez.Fonts.mip_xtiny; }
        if (p == 19) { return Rez.Fonts.mip_tiny; }
        if (p == 20) { return Rez.Fonts.mip_small; }
        if (p == 21) { return Rez.Fonts.mip_medium; }
        if (p == 22) { return Rez.Fonts.mip_large; }
        if (p == 23) { return Rez.Fonts.mip_num_mild; }
        if (p == 24) { return Rez.Fonts.mip_num_medium; }
        if (p == 25) { return Rez.Fonts.mip_num_hot; }
        if (p == 26) { return Rez.Fonts.mip_num_thai; }
        if (p == 27) { return Rez.Fonts.mip_xtiny_l5; }
        if (p == 28) { return Rez.Fonts.mip_tiny_l5; }
        if (p == 29) { return Rez.Fonts.mip_small_l5; }
        if (p == 30) { return Rez.Fonts.mip_medium_l5; }
        if (p == 31) { return Rez.Fonts.mip_large_l5; }
        if (p == 32) { return Rez.Fonts.mip_num_mild_l5; }
        if (p == 33) { return Rez.Fonts.mip_num_medium_l5; }
        if (p == 34) { return Rez.Fonts.mip_num_hot_l5; }
        if (p == 35) { return Rez.Fonts.mip_num_thai_l5; }
        if (p == 36) { return Rez.Fonts.mip_xtiny_l6; }
        if (p == 37) { return Rez.Fonts.mip_tiny_l6; }
        if (p == 38) { return Rez.Fonts.mip_small_l6; }
        if (p == 39) { return Rez.Fonts.mip_medium_l6; }
        if (p == 40) { return Rez.Fonts.mip_large_l6; }
        if (p == 41) { return Rez.Fonts.mip_num_mild_l6; }
        if (p == 42) { return Rez.Fonts.mip_num_medium_l6; }
        if (p == 43) { return Rez.Fonts.mip_num_hot_l6; }
        if (p == 44) { return Rez.Fonts.mip_num_thai_l6; }
        return Rez.Fonts.mip_xtiny;
    }
}
