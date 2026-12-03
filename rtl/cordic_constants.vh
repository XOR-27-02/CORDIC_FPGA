// Quantized constants from model/cordic.py for the 20-bit internal formats.
// Include these functions inside a CORDIC module.
function signed [19:0] cordic_atan;
    input [3:0] stage;
    begin
        case (stage)
            4'd0:  cordic_atan = 20'sd131072;
            4'd1:  cordic_atan = 20'sd77376;
            4'd2:  cordic_atan = 20'sd40884;
            4'd3:  cordic_atan = 20'sd20753;
            4'd4:  cordic_atan = 20'sd10417;
            4'd5:  cordic_atan = 20'sd5213;
            4'd6:  cordic_atan = 20'sd2607;
            4'd7:  cordic_atan = 20'sd1304;
            4'd8:  cordic_atan = 20'sd652;
            4'd9:  cordic_atan = 20'sd326;
            4'd10: cordic_atan = 20'sd163;
            4'd11: cordic_atan = 20'sd81;
            4'd12: cordic_atan = 20'sd41;
            4'd13: cordic_atan = 20'sd20;
            4'd14: cordic_atan = 20'sd10;
            4'd15: cordic_atan = 20'sd5;
            default: cordic_atan = 20'sbx;
        endcase
    end
endfunction

function signed [19:0] cordic_inverse_gain;
    input integer iterations;
    begin
        case (iterations)
            1: cordic_inverse_gain = 20'sd185364;
            2: cordic_inverse_gain = 20'sd165794;
            3: cordic_inverse_gain = 20'sd160844;
            4: cordic_inverse_gain = 20'sd159602;
            5: cordic_inverse_gain = 20'sd159291;
            6: cordic_inverse_gain = 20'sd159214;
            7: cordic_inverse_gain = 20'sd159194;
            8: cordic_inverse_gain = 20'sd159189;
            9, 10, 11, 12, 13, 14, 15, 16: cordic_inverse_gain = 20'sd159188;
            default: cordic_inverse_gain = 20'sbx;
        endcase
    end
endfunction
