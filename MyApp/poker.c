#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>


enum Combos {
    HIGH_CARD,
    PAIR,
    TWO_PAIR,
    THREE_OF_A_KIND,
    STRAIGHT,
    FLUSH,
    FULL_HOUSE,
    POKER,
    STRAIGHT_FLUSH,
};


const int CARD_T = 10;
const int CARD_J = 11;
const int CARD_Q = 12;
const int CARD_K = 0;
const int CARD_A = 1;

enum Suits {
    HEARTS,
    DIAMONDS,
    SPADES,
    CLUBS,
};

const int EMPTY = -1; // used for both values and suits

/* Parse the number of players at the table for the bonus extension.
 * IMPORTANT: Do not modify this function! */
static int parse_players(int argc, char **argv)
{
    switch (argc)
    {
        case 1:
            return 2;
        case 2:
            return atoi(argv[1]);
        default:
            return 0;
    }
}

int get_num_from_suit(char suit)
{
    switch (suit)
    {
        case 'h':
            return HEARTS;
        case 'd':
            return DIAMONDS;
        case 's':
            return SPADES;
        case 'c':
            return CLUBS;
        default:
            return EMPTY;
    }
}

int get_num_from_val(char val)
{
    if (val >= '2' && val <= '9')
        return val - '0';
    switch (val)
    {
        case 'T':
            return CARD_T;
        case 'J':
            return CARD_J;
        case 'Q':
            return CARD_Q;
        case 'K':
            return CARD_K;
        case 'A':
            return CARD_A;
        default:
            return EMPTY;
    }
}

void init_1D_array(int len, int array[len], int val)
{
    for (int i = 0; i < len; i++)
        array[i] = val;
}

/**
 * Initialises each member of array[x][y] to val (int)
 * @param x
 * @param y
 * @param array
 * @param val
 */
void init_2D_array(int x, int y, int array[x][y], int val)
{
    for (int i = 0; i < x; i++)
        init_1D_array(y, array[i], val);
}

void get_values_and_suits(char player[4], char table[10], bool values[4][13])
{
    for (int i = 0; i < 7; i++)
    {
        char *current_set = (i < 2) ? player : table;
        int index = current_set == table ? (i - 2) * 2 : i * 2; // == 0, 1, 0, 1, ..

        int val  = get_num_from_val(current_set[index]);
        int suit = get_num_from_suit(current_set[index + 1]);

        values[suit][val] = true;
    }
}

void get_high_cards(char player[4],
                    char table[10],
                    int high_cards[7],
                    bool used_cards[4][13])
{
    int card_count_all[13];
    for (int i = 0; i < 13; i++)
    {
        card_count_all[i] = 0;
    }
    for (int i = 0; i < 7; i++)
    {
        char *curr_hand    = i < 2 ? player : table;
        int index          = i >= 2 ? (i - 2) * 2 : i * 2;
        int curr_hand_val  = get_num_from_val(curr_hand[index]);
        int curr_hand_suit = get_num_from_suit(curr_hand[index + 1]);

        if (used_cards[curr_hand_suit][curr_hand_val] == 0)
        {
            card_count_all[curr_hand_val]++;
        }
    }
    // sort cards_all
    int count = 0;
    for (int i = 14; i > 1; i--)
    {
        if (card_count_all[i % 13] > 0)
        {
            high_cards[count] = i % 13;
            count++;
        }
        if (count == 7)
        {
            break;
        }
    }
}

int get_same_value_card_count(bool values[4][13], int index)
{
    return values[HEARTS][index % 13] + values[DIAMONDS][index % 13]
           + values[SPADES][index % 13] + values[CLUBS][index % 13];
}

int get_straight(bool values[4][13])
{
    // Eval: straight
    int consecutive = 0;
    int straight_highest_val;
    int high = EMPTY;

    for (int v = 1; v <= 14; v++)
    {
        int same_val_count = get_same_value_card_count(values, v);
        if (same_val_count > 0)
        {
            consecutive++;
            straight_highest_val = v;
        }
        else
        {
            consecutive = 0;
        }

        if (consecutive >= 5)
        {
            high = straight_highest_val % 13;
        }
    }
    return high;
}

/**
 * @returns value of the 4-set or EMPTY if there is none
 */
int get_four_of_a_kind(bool values[4][13], bool used_cards[4][13])
{
    // Eval: poker
    for (int v = 1; v <= 14; v++)
    {
        int same_val_count = get_same_value_card_count(values, v);

        // poker
        if (same_val_count == 4)
        {
            for (int i = 0; i < 4; i++)
            {
                used_cards[i][v % 13] = true;
            }
            return v % 13;
        }
    }
    return EMPTY;
}

int get_three_of_a_kind(bool values[4][13],
                        bool used_cards[4][13],
                        int *pair_count,
                        int pairs[3])
{
    int three_pair_val = EMPTY;
    // Eval: three of a kind
    for (int v = 2; v <= 14; v++)
    {
        int same_val_count = get_same_value_card_count(values, v);
        if (same_val_count != 3)
        {
            continue;
        }
        if (three_pair_val > EMPTY)
        {
            // in case there are two three-of-a-kinds,
            // count the lower one as a pair
            pairs[*pair_count] = three_pair_val;
            (*pair_count)++;
        }
        three_pair_val = v % 13;
        for (int i = 0; i < 4; i++)
        {
            if (values[i][v % 13] > 0)
            {
                used_cards[i][v % 13] = true;
            }
        }
    }
    return three_pair_val;
}

int get_pairs(bool values[4][13], bool used_cards[4][13], int pair_count, int pairs[3])
{
    // Eval: pairs
    for (int v = 2; v <= 14; v++)
    {
        int same_val_count = get_same_value_card_count(values, v);
        if (same_val_count != 2)
        {
            continue;
        }
        pairs[pair_count] = v % 13;
        (pair_count)++;
        for (int i = 0; i < 4; i++)
        {
            if (values[i][v % 13] > 0)
            {
                used_cards[i][v % 13] = true;
            }
        }
        if (pair_count == 3)
        {
            // only two pairs are possible, remove the lowest pair
            for (int i = 0; i < 4; i++)
            {
                used_cards[i][pairs[0]] = false;
            }
        }
    }
    return pair_count;
}

/**
 * Values are stored in the arrays flush_high
 * @returns value of the suit (suit) of the flush or -1 if there is none
 */
int get_flush(bool values[4][13], int flush_high[4][7])
{
    int suit = EMPTY;
    for (int f = 0; f < 4; f++)
    {
        int same_suit = 0;
        for (int v = 14; v > CARD_A; v--)
        {
            if (values[f][v % 13] > 0)
            {
                flush_high[f][same_suit] = v % 13;
                same_suit++;
            }
            if (same_suit >= 5)
            {
                suit = f;
            }
        }
    }
    return suit;
}

int get_straight_flush(bool values[4][13])
{
    int high = EMPTY;
    for (int f = 0; f < 4; f++)
    {
        int consecutive = 0;
        for (int v = 1; v <= 14; v++)
        {
            if (values[f][v % 13])
            {
                consecutive++;
            }
            else
            {
                consecutive = 0;
            }
            if (consecutive >= 5)
            {
                high = v % 13;
            }
        }
    }
    return high;
}

void assign_to_hand(int hand[6], int combo, int a, int b, int c, int d, int e)
{
    hand[0] = combo;
    hand[1] = a;
    hand[2] = b;
    hand[3] = c;
    hand[4] = d;
    hand[5] = e;
}

void init_values_used_cards(bool values[4][13], bool used_cards[4][13])
{
    for (int i = 0; i < 4; i++)
    {
        for (int j = 0; j < 13; j++)
        {
            values[i][j]     = false;
            used_cards[i][j] = false;
        }
    }
}

void get_hand(char player[4], char table[10], int hand[6])
{
    bool values[4][13];
    bool used_cards[4][13];
    init_values_used_cards(values, used_cards);
    get_values_and_suits(player, table, values);

    int high_cards[7]; // highest to lowest
    init_1D_array(7, high_cards, EMPTY);
    int pairs[3]; // contains card values of pairs
    init_1D_array(3, pairs, EMPTY);
    int pair_count = 0;
    int flush_high[4][7];
    init_2D_array(4, 7, flush_high, EMPTY);
    int straight_flush_high = get_straight_flush(values);
    if (straight_flush_high != EMPTY)
    {
        assign_to_hand(hand,
                       STRAIGHT_FLUSH,
                       straight_flush_high,
                       straight_flush_high - 1,
                       straight_flush_high - 2,
                       straight_flush_high - 3,
                       straight_flush_high - 4);
        return;
    }
    int poker_val = get_four_of_a_kind(values, used_cards);
    if (poker_val > EMPTY)
    {
        get_high_cards(player, table, high_cards, used_cards);
        assign_to_hand(
                hand, POKER, poker_val, poker_val, poker_val, poker_val, high_cards[0]);
        return;
    }
    int flush_suit     = get_flush(values, flush_high);
    int straight_high  = get_straight(values);
    int three_pair_val = get_three_of_a_kind(values, used_cards, &pair_count, pairs);
    pair_count         = get_pairs(values, used_cards, pair_count, pairs);
    get_high_cards(player, table, high_cards, used_cards);

    if (three_pair_val > EMPTY && pair_count > 0)
    {
        assign_to_hand(hand,
                       FULL_HOUSE,
                       three_pair_val,
                       three_pair_val,
                       three_pair_val,
                       pairs[pair_count - 1],
                       pairs[pair_count - 1]);
    }
    else if (flush_suit != EMPTY)
    {
        assign_to_hand(hand,
                       FLUSH,
                       flush_high[flush_suit][0],
                       flush_high[flush_suit][1],
                       flush_high[flush_suit][2],
                       flush_high[flush_suit][3],
                       flush_high[flush_suit][4]);
    }
    else if (straight_high != EMPTY)
    {
        assign_to_hand(hand,
                       STRAIGHT,
                       straight_high,
                       straight_high - 1,
                       straight_high - 2,
                       straight_high - 3,
                       straight_high - 4);
    }
    else if (three_pair_val > EMPTY)
    {
        assign_to_hand(hand,
                       THREE_OF_A_KIND,
                       three_pair_val,
                       three_pair_val,
                       three_pair_val,
                       high_cards[0],
                       high_cards[1]);
    }
    else if (pair_count >= 2)
    {
        assign_to_hand(hand,
                       TWO_PAIR,
                       pairs[pair_count - 1],
                       pairs[pair_count - 1],
                       pairs[pair_count - 2],
                       pairs[pair_count - 2],
                       high_cards[0]);
    }
    else if (pair_count == 1)
    {
        assign_to_hand(hand,
                       PAIR,
                       pairs[pair_count - 1],
                       pairs[pair_count - 1],
                       high_cards[0],
                       high_cards[1],
                       high_cards[2]);
    }
    else
    {
        assign_to_hand(hand,
                       HIGH_CARD,
                       high_cards[0],
                       high_cards[1],
                       high_cards[2],
                       high_cards[3],
                       high_cards[4]);
    }
}

bool verify_cards(int player_count, char players_list[player_count][4], char table[10])
{
    int all_cards[4][13]; // counts all cards to check if there are no duplicates
    init_2D_array(4, 13, all_cards, 0);

    // counts cards and checks their values and suits
    for (int player_idx = 0; player_idx < player_count + 1; player_idx++)
    {
        bool player = player_idx < player_count;
        char *current_player =
                (player_idx < player_count) ? players_list[player_idx] : table;
        for (int card = 0; card < 5; card++)
        {
            char curr_val  = current_player[2 * card];
            char curr_suit = current_player[2 * card + 1];

            int curr_val_int = get_num_from_val(curr_val);
            if (curr_val_int == EMPTY)
            {
                fprintf(stderr, "Invalid card value %c\n", curr_val);
                return false;
            }
            int curr_suit_int = get_num_from_suit(curr_suit);
            if (curr_suit_int == EMPTY)
            {
                fprintf(stderr, "Invalid card suit %c\n", curr_suit);
                return false;
            }
            all_cards[curr_suit_int][curr_val_int]++;

            if (player && card == 1) // player only has 2 cards
                break;
        }
    }
    // check for duplicates
    for (int i = 0; i < 4; i++)
    {
        for (int j = 0; j < 13; j++)
        {
            if (all_cards[i][j] > 1)
            {
                fprintf(stderr, "Duplicate cards\n");
                return false;
            }
        }
    }
    return true;
}

int input_cards(int player_count, char players_list[player_count][4], char table[10])
{
    for (int set_idx = 0; set_idx < player_count + 1; set_idx++)
    {
        int char_count         = 0;
        int card_count         = 0;
        int whitespaces        = 0;
        char *current_player   = set_idx < player_count ? players_list[set_idx] : table;
        int desired_card_count = current_player == table ? 5 : 2;
        while (card_count < desired_card_count)
        {
            int ch = getchar();
            if (ch == ' ' || ch == '\n' || ch == '\t' || ch == '\r' || ch == '\v'
                || ch == '\f')
            {
                if (char_count % 2 == 0)
                {
                    whitespaces++;
                }
                else
                {
                    fprintf(stderr, "Invalid input format (excess whitespace)\n");
                    return 0;
                }
            }
            else if (ch == EOF)
            {
                if (card_count > 0 || set_idx > 0)
                {
                    fprintf(stderr, "Invalid input format (unexpected EOF)\n");
                    return 0;
                }
                return -1;
            }
            else
            {
                current_player[char_count] = (char) ch;
                char_count++;
                if (char_count % 2 == 0)
                {
                    card_count++;
                }
            }
            if (card_count == desired_card_count && whitespaces < card_count - 1)
            {
                fprintf(stderr, "Invalid input format (missing whitespace)\n");
                return 0;
            }
        }
        if (char_count != desired_card_count * 2)
        {
            fprintf(stderr, "Invalid input format (card length)\n");
            return 0;
        }
        if (card_count != desired_card_count)
        {
            fprintf(stderr, "Invalid input format (card number)\n");
            return 0;
        }
        int last = getchar();
        if (last != '\n')
        {
            fprintf(stderr, "Invalid input format\n");
            return 0;
        }
    }
    return 1;
}

int max_in_a_column(int len, int hand[len][6], int col, const bool candidates[len])
{
    int max = -2;
    for (int i = 0; i < len; i++)
    {
        int val = hand[i][col];
        if ((val == CARD_A || val == CARD_K) && col > 0)
        {
            val += 13;
        }
        if (val > max && candidates[i])
        {
            max = val;
        }
    }
    return max;
}

int get_winner(int players, int hands[players][6])
{
    bool candidates[players];
    for (int i = 0; i < players; i++)
    {
        candidates[i] = true;
    }
    int winner = 0;
    for (int c = 0; c < 6; c++)
    {
        int max        = max_in_a_column(players, hands, c, candidates);
        int high_count = 0;
        int last_high  = EMPTY;
        for (int p = 0; p < players; p++)
        {
            if (!candidates[p])
                continue;
            int val = hands[p][c];
            if (c > 0 && (val == CARD_A || val == CARD_K))
            {
                val += 13;
            }

            if (val == max)
            {
                high_count++;
                last_high = p + 1;
            }
            else
            {
                candidates[p] = 0;
            }
        }
        if (high_count == 1)
        {
            winner = last_high;
            break;
        }
    }

    return winner;
}

void print_hand(int hand[6])
{
    printf("[%d", hand[0]);
    for (int i = 1; i < 6; i++)
    {
        printf(", %d", hand[i]);
    }
    printf("]\n");
}

int play_from_stdin(int argc, char **argv)
{
    int players = parse_players(argc, argv);

    if (players <= 1 || players > 8)
    {
        fprintf(stderr, "Wrong number of players: %d\n", players);
        return 1;
    }

    int end_controller;
    // for returning different values
    // 1 = continue evaluating, -1 = EOF reached (no problems), 0 = error
    do
    {
        // each row has format = XfXf;
        // where X = card value, f = card suit
        char players_list[players][4];
        char table[10] = "          "; // 5 * Xf
        for (int i = 0; i < players; i++)
        {
            for (int j = 0; j < 4; j++)
            {
                players_list[i][j] = ' ';
            }
        }
        end_controller = input_cards(players, players_list, table);
        if (end_controller == 0)
        {
            return 2;
        }
        if (end_controller == -1)
        {
            return EXIT_SUCCESS;
        }
        if (!verify_cards(players, players_list, table))
        {
            return 3;
        }
        /**/
        int hands[players][6];
        // [0]: winning combo; [1..]: best cards
        init_2D_array(players, 6, hands, EMPTY);
        for (int i = 0; i < players; i++)
        {
            get_hand(players_list[i], table, hands[i]);
        }

        const int winner = get_winner(players, hands);
        if (winner == 0)
            printf("Draw\n");
        else
            printf("Player %i wins\n", winner);
    }
    while (end_controller == 1);

    return EXIT_SUCCESS;
}
