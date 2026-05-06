export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[]

export type Database = {
  // Allows to automatically instantiate createClient with right options
  // instead of createClient<Database, { PostgrestVersion: 'XX' }>(URL, KEY)
  __InternalSupabase: {
    PostgrestVersion: "14.5"
  }
  graphql_public: {
    Tables: {
      [_ in never]: never
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      graphql: {
        Args: {
          extensions?: Json
          operationName?: string
          query?: string
          variables?: Json
        }
        Returns: Json
      }
    }
    Enums: {
      [_ in never]: never
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
  public: {
    Tables: {
      host_payout_accounts: {
        Row: {
          account_holder_name: string
          bank_name: string
          created_at: string
          host_id: string
          iban: string
          id: string
          method: string
          updated_at: string
        }
        Insert: {
          account_holder_name: string
          bank_name: string
          created_at?: string
          host_id: string
          iban: string
          id?: string
          method: string
          updated_at?: string
        }
        Update: {
          account_holder_name?: string
          bank_name?: string
          created_at?: string
          host_id?: string
          iban?: string
          id?: string
          method?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "host_payout_accounts_host_id_fkey"
            columns: ["host_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      host_subscriptions: {
        Row: {
          created_at: string
          expires_at: string
          host_id: string
          id: string
          plan_id: string
          starts_at: string
          status: Database["public"]["Enums"]["subscription_status"]
          updated_at: string
        }
        Insert: {
          created_at?: string
          expires_at: string
          host_id: string
          id?: string
          plan_id: string
          starts_at: string
          status?: Database["public"]["Enums"]["subscription_status"]
          updated_at?: string
        }
        Update: {
          created_at?: string
          expires_at?: string
          host_id?: string
          id?: string
          plan_id?: string
          starts_at?: string
          status?: Database["public"]["Enums"]["subscription_status"]
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "host_subscriptions_host_id_fkey"
            columns: ["host_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "host_subscriptions_plan_id_fkey"
            columns: ["plan_id"]
            isOneToOne: false
            referencedRelation: "subscription_plans"
            referencedColumns: ["id"]
          },
        ]
      }
      hostel_images: {
        Row: {
          created_at: string
          hostel_id: string
          id: string
          is_cover: boolean
          url: string
        }
        Insert: {
          created_at?: string
          hostel_id: string
          id?: string
          is_cover?: boolean
          url: string
        }
        Update: {
          created_at?: string
          hostel_id?: string
          id?: string
          is_cover?: boolean
          url?: string
        }
        Relationships: [
          {
            foreignKeyName: "hostel_images_hostel_id_fkey"
            columns: ["hostel_id"]
            isOneToOne: false
            referencedRelation: "hostels"
            referencedColumns: ["id"]
          },
        ]
      }
      hostels: {
        Row: {
          address: string
          avg_rating: number
          city: string
          country: string
          created_at: string
          description: string | null
          host_id: string
          id: string
          latitude: number
          longitude: number
          name: string
          status: Database["public"]["Enums"]["hostel_status"]
          updated_at: string
        }
        Insert: {
          address: string
          avg_rating?: number
          city: string
          country: string
          created_at?: string
          description?: string | null
          host_id: string
          id?: string
          latitude: number
          longitude: number
          name: string
          status?: Database["public"]["Enums"]["hostel_status"]
          updated_at?: string
        }
        Update: {
          address?: string
          avg_rating?: number
          city?: string
          country?: string
          created_at?: string
          description?: string | null
          host_id?: string
          id?: string
          latitude?: number
          longitude?: number
          name?: string
          status?: Database["public"]["Enums"]["hostel_status"]
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "hostels_host_id_fkey"
            columns: ["host_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      profiles: {
        Row: {
          created_at: string
          email: string
          full_name: string
          id: string
          phone: string | null
          role: Database["public"]["Enums"]["user_role"]
          status: Database["public"]["Enums"]["profile_status"]
          updated_at: string
        }
        Insert: {
          created_at?: string
          email: string
          full_name: string
          id: string
          phone?: string | null
          role?: Database["public"]["Enums"]["user_role"]
          status?: Database["public"]["Enums"]["profile_status"]
          updated_at?: string
        }
        Update: {
          created_at?: string
          email?: string
          full_name?: string
          id?: string
          phone?: string | null
          role?: Database["public"]["Enums"]["user_role"]
          status?: Database["public"]["Enums"]["profile_status"]
          updated_at?: string
        }
        Relationships: []
      }
      reviews: {
        Row: {
          comment: string | null
          created_at: string
          guest_id: string
          id: string
          rating: number
          slot_booking_id: string
        }
        Insert: {
          comment?: string | null
          created_at?: string
          guest_id: string
          id?: string
          rating: number
          slot_booking_id: string
        }
        Update: {
          comment?: string | null
          created_at?: string
          guest_id?: string
          id?: string
          rating?: number
          slot_booking_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "reviews_guest_id_fkey"
            columns: ["guest_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "reviews_slot_booking_id_fkey"
            columns: ["slot_booking_id"]
            isOneToOne: true
            referencedRelation: "slot_bookings"
            referencedColumns: ["id"]
          },
        ]
      }
      room_slots: {
        Row: {
          id: string
          label: string | null
          room_type_id: string
          slot_number: number
        }
        Insert: {
          id?: string
          label?: string | null
          room_type_id: string
          slot_number: number
        }
        Update: {
          id?: string
          label?: string | null
          room_type_id?: string
          slot_number?: number
        }
        Relationships: [
          {
            foreignKeyName: "room_slots_room_type_id_fkey"
            columns: ["room_type_id"]
            isOneToOne: false
            referencedRelation: "room_types"
            referencedColumns: ["id"]
          },
        ]
      }
      room_types: {
        Row: {
          created_at: string
          description: string | null
          hostel_id: string
          id: string
          is_active: boolean
          name: string
          price_per_night: number
          type: Database["public"]["Enums"]["room_type_enum"]
          updated_at: string
        }
        Insert: {
          created_at?: string
          description?: string | null
          hostel_id: string
          id?: string
          is_active?: boolean
          name: string
          price_per_night: number
          type: Database["public"]["Enums"]["room_type_enum"]
          updated_at?: string
        }
        Update: {
          created_at?: string
          description?: string | null
          hostel_id?: string
          id?: string
          is_active?: boolean
          name?: string
          price_per_night?: number
          type?: Database["public"]["Enums"]["room_type_enum"]
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "room_types_hostel_id_fkey"
            columns: ["hostel_id"]
            isOneToOne: false
            referencedRelation: "hostels"
            referencedColumns: ["id"]
          },
        ]
      }
      slot_blocks: {
        Row: {
          created_by: string
          end_date: string
          id: string
          reason: string | null
          slot_id: string
          start_date: string
        }
        Insert: {
          created_by: string
          end_date: string
          id?: string
          reason?: string | null
          slot_id: string
          start_date: string
        }
        Update: {
          created_by?: string
          end_date?: string
          id?: string
          reason?: string | null
          slot_id?: string
          start_date?: string
        }
        Relationships: [
          {
            foreignKeyName: "slot_blocks_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "slot_blocks_slot_id_fkey"
            columns: ["slot_id"]
            isOneToOne: false
            referencedRelation: "room_slots"
            referencedColumns: ["id"]
          },
        ]
      }
      slot_bookings: {
        Row: {
          check_in: string
          check_out: string
          created_at: string
          guest_id: string | null
          id: string
          payment_deadline: string | null
          payment_status: Database["public"]["Enums"]["payment_status"]
          reference_transfer_number: string | null
          slot_id: string | null
          status: Database["public"]["Enums"]["booking_status"]
          total_price: number
          updated_at: string
        }
        Insert: {
          check_in: string
          check_out: string
          created_at?: string
          guest_id?: string | null
          id?: string
          payment_deadline?: string | null
          payment_status?: Database["public"]["Enums"]["payment_status"]
          reference_transfer_number?: string | null
          slot_id?: string | null
          status?: Database["public"]["Enums"]["booking_status"]
          total_price: number
          updated_at?: string
        }
        Update: {
          check_in?: string
          check_out?: string
          created_at?: string
          guest_id?: string | null
          id?: string
          payment_deadline?: string | null
          payment_status?: Database["public"]["Enums"]["payment_status"]
          reference_transfer_number?: string | null
          slot_id?: string | null
          status?: Database["public"]["Enums"]["booking_status"]
          total_price?: number
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "slot_bookings_guest_id_fkey"
            columns: ["guest_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "slot_bookings_slot_id_fkey"
            columns: ["slot_id"]
            isOneToOne: false
            referencedRelation: "room_slots"
            referencedColumns: ["id"]
          },
        ]
      }
      subscription_plans: {
        Row: {
          created_at: string
          description: string | null
          id: string
          is_active: boolean
          name: string
          price_per_month: number
        }
        Insert: {
          created_at?: string
          description?: string | null
          id?: string
          is_active?: boolean
          name: string
          price_per_month: number
        }
        Update: {
          created_at?: string
          description?: string | null
          id?: string
          is_active?: boolean
          name?: string
          price_per_month?: number
        }
        Relationships: []
      }
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      can_review_booking: { Args: { p_booking_id: string }; Returns: boolean }
      check_booking_immutable_cols: {
        Args: {
          p_booking_id: string
          p_check_in: string
          p_check_out: string
          p_guest_id: string
          p_slot_id: string
          p_total_price: number
        }
        Returns: boolean
      }
      check_booking_owner: { Args: { p_booking_id: string }; Returns: boolean }
      check_guest_booking_is_updatable: {
        Args: { p_booking_id: string }
        Returns: boolean
      }
      check_host_owns_booking: {
        Args: { p_booking_id: string }
        Returns: boolean
      }
      check_host_owns_slot: { Args: { p_slot_id: string }; Returns: boolean }
      check_slot_is_bookable: { Args: { p_slot_id: string }; Returns: boolean }
      get_hostel_avg_rating: { Args: { p_hostel_id: string }; Returns: number }
      get_my_role: {
        Args: never
        Returns: Database["public"]["Enums"]["user_role"]
      }
    }
    Enums: {
      booking_status:
        | "awaiting_confirmation"
        | "confirmed"
        | "cancelled"
        | "completed"
        | "rejected"
      hostel_status: "pending" | "active" | "rejected" | "suspended"
      payment_status: "pending_verification" | "verified" | "rejected"
      profile_status: "active" | "banned"
      room_type_enum: "share" | "private"
      subscription_status: "active" | "expired"
      user_role: "guest" | "host" | "admin"
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
}

type DatabaseWithoutInternals = Omit<Database, "__InternalSupabase">

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] &
        DefaultSchema["Views"])
    ? (DefaultSchema["Tables"] &
        DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
        Row: infer R
      }
      ? R
      : never
    : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Insert: infer I
      }
      ? I
      : never
    : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Update: infer U
      }
      ? U
      : never
    : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never = never,
> = DefaultSchemaEnumNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
    ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
    : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never = never,
> = PublicCompositeTypeNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
    ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
    : never

export const Constants = {
  graphql_public: {
    Enums: {},
  },
  public: {
    Enums: {
      booking_status: [
        "awaiting_confirmation",
        "confirmed",
        "cancelled",
        "completed",
        "rejected",
      ],
      hostel_status: ["pending", "active", "rejected", "suspended"],
      payment_status: ["pending_verification", "verified", "rejected"],
      profile_status: ["active", "banned"],
      room_type_enum: ["share", "private"],
      subscription_status: ["active", "expired"],
      user_role: ["guest", "host", "admin"],
    },
  },
} as const
