module enum_tb;

    typedef enum logic [2:0] {
        ST_RESET = 3'b001,
        ST_IDLE  = 3'b010,
        ST_TX    = 3'b100
    }   fsm_state_t;

    fsm_state_t current_state, next_state;

    initial begin 
        current_state = ST_RESET;

        $display("State Name : %s", current_state.name());
        $display("Next State : %s", current_state.next());
        $display("Prev State : %s", current_state.prev()); 
    end
endmodule 